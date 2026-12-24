import '../../bed_matrix/domain/bed_status_policy.dart';

enum TwinLens { occupancy, cashflow, maintenance, vacancy }

class TwinBedSnapshot {
  final String bedId;
  final String bedLabel;
  final String status; // vacant | occupied | vacating | hold
  final String? residentName;
  final double unpaidDue;

  const TwinBedSnapshot({
    required this.bedId,
    required this.bedLabel,
    required this.status,
    this.residentName,
    this.unpaidDue = 0,
  });
}

class TwinRoomNode {
  final String roomId;
  final String roomNumber;
  final int floorNumber;
  final int sharingType;
  final bool isAc;
  final double monthlyRent;
  final List<TwinBedSnapshot> beds;
  final double unpaidDueTotal;
  final int unpaidDueCount;
  final int openLogCount;
  final int openIncidentCount;

  const TwinRoomNode({
    required this.roomId,
    required this.roomNumber,
    required this.floorNumber,
    required this.sharingType,
    required this.isAc,
    required this.monthlyRent,
    required this.beds,
    required this.unpaidDueTotal,
    required this.unpaidDueCount,
    required this.openLogCount,
    required this.openIncidentCount,
  });

  int get totalBeds => beds.length;
  int get vacantBeds => beds.where((b) => b.status == 'vacant').length;
  int get occupiedBeds => beds.where((b) => b.status == 'occupied').length;
  int get vacatingBeds => beds.where((b) => b.status == 'vacating').length;
  int get holdBeds => beds.where((b) => b.status == 'hold').length;
  int get totalOpenIssues => openLogCount + openIncidentCount;

  String? get firstVacantBedId {
    for (final b in beds) {
      if (b.status == 'vacant') return b.bedId;
    }
    return null;
  }
}

class TwinFloorTier {
  final int floorNumber;
  final List<TwinRoomNode> rooms;

  const TwinFloorTier({
    required this.floorNumber,
    required this.rooms,
  });

  int get totalBeds => rooms.fold(0, (s, r) => s + r.totalBeds);
  int get vacantBeds => rooms.fold(0, (s, r) => s + r.vacantBeds);
  int get vacatingBeds => rooms.fold(0, (s, r) => s + r.vacatingBeds);
  double get unpaidDueTotal => rooms.fold(0.0, (s, r) => s + r.unpaidDueTotal);
  int get openIssuesTotal => rooms.fold(0, (s, r) => s + r.totalOpenIssues);
}

class BuildingTwinModel {
  final String propertyName;
  final List<TwinFloorTier> floorsTopDown;
  final int totalRooms;
  final int totalBeds;
  final int totalVacant;
  final int totalVacating;
  final double totalUnpaidDues;
  final int totalOpenIssues;

  const BuildingTwinModel({
    required this.propertyName,
    required this.floorsTopDown,
    required this.totalRooms,
    required this.totalBeds,
    required this.totalVacant,
    required this.totalVacating,
    required this.totalUnpaidDues,
    required this.totalOpenIssues,
  });
}

class BuildingTwinEngine {
  BuildingTwinEngine._();

  static BuildingTwinModel build({
    required String propertyName,
    required List<Map<String, dynamic>> rooms,
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> residents,
    required List<Map<String, dynamic>> dues,
    required List<Map<String, dynamic>> userLogs,
    required List<Map<String, dynamic>> incidents,
  }) {
    final residentById = <String, Map<String, dynamic>>{
      for (final r in residents) (r['id'] as String? ?? ''): r,
    };

    final unpaidByResident = <String, double>{};
    final unpaidByRoomNum = <String, double>{};
    final unpaidCountByRoomNum = <String, int>{};
    for (final d in dues) {
      if ((d['status'] as String? ?? '').toLowerCase() == 'paid') continue;
      final amt = (d['amount'] as num?)?.toDouble() ?? 0.0;
      final rId = (d['resident_id'] as String? ?? '').trim();
      final roomNum = (d['room_number'] as String? ?? '').trim();
      if (rId.isNotEmpty) {
        unpaidByResident[rId] = (unpaidByResident[rId] ?? 0.0) + amt;
      }
      if (roomNum.isNotEmpty) {
        unpaidByRoomNum[roomNum] = (unpaidByRoomNum[roomNum] ?? 0.0) + amt;
        unpaidCountByRoomNum[roomNum] =
            (unpaidCountByRoomNum[roomNum] ?? 0) + 1;
      }
    }

    final openLogsByRoomNum = <String, int>{};
    for (final l in userLogs) {
      if ((l['status'] as String? ?? '').toLowerCase() == 'resolved') continue;
      final roomNum = (l['room_number'] as String? ?? '').trim();
      if (roomNum.isNotEmpty) {
        openLogsByRoomNum[roomNum] = (openLogsByRoomNum[roomNum] ?? 0) + 1;
      }
    }

    final openIncByRoomNum = <String, int>{};
    for (final inc in incidents) {
      if ((inc['status'] as String? ?? 'Open').toLowerCase() == 'resolved') {
        continue;
      }
      final roomNum = (inc['room_number'] as String? ?? '').trim();
      if (roomNum.isNotEmpty) {
        openIncByRoomNum[roomNum] = (openIncByRoomNum[roomNum] ?? 0) + 1;
      }
    }

    final bedsByRoomId = <String, List<TwinBedSnapshot>>{};
    for (final b in beds) {
      final roomId = (b['room_id'] as String? ?? '').trim();
      final rId = (b['resident_id'] as String? ?? '').trim();
      final rawStatus = (b['status'] as String? ?? '').toLowerCase().trim();
      String normStatus;
      if (BedStatusPolicy.isVacating(rawStatus)) {
        normStatus = 'vacating';
      } else if (BedStatusPolicy.isAdvanceHold(rawStatus) ||
          rawStatus == 'maintenance') {
        normStatus = 'hold';
      } else if (rawStatus == 'occupied' || rId.isNotEmpty) {
        normStatus = 'occupied';
      } else {
        normStatus = 'vacant';
      }
      final resName = rId.isNotEmpty
          ? (residentById[rId]?['name'] as String?)
          : (normStatus == 'hold' ? (b['hold_name'] as String?) : null);

      bedsByRoomId.putIfAbsent(roomId, () => []).add(
            TwinBedSnapshot(
              bedId: (b['id'] as String? ?? '').trim(),
              bedLabel: (b['bed_label'] as String? ?? '').trim(),
              status: normStatus,
              residentName: resName,
              unpaidDue: rId.isNotEmpty ? (unpaidByResident[rId] ?? 0.0) : 0.0,
            ),
          );
    }

    final floorMap = <int, List<TwinRoomNode>>{};
    for (final r in rooms) {
      final roomId = (r['id'] as String? ?? '').trim();
      final roomNum = (r['room_number'] as String? ?? '').trim();
      final floor = (r['floor_number'] as num?)?.toInt() ?? 1;
      final roomBeds = bedsByRoomId[roomId] ?? const <TwinBedSnapshot>[];
      roomBeds.sort((a, b) => a.bedLabel.compareTo(b.bedLabel));
      final node = TwinRoomNode(
        roomId: roomId,
        roomNumber: roomNum,
        floorNumber: floor,
        sharingType: (r['sharing_type'] as num?)?.toInt() ?? 2,
        isAc: (r['is_ac'] as num?)?.toInt() == 1,
        monthlyRent: (r['monthly_rent'] as num?)?.toDouble() ?? 0.0,
        beds: roomBeds,
        unpaidDueTotal: unpaidByRoomNum[roomNum] ?? 0.0,
        unpaidDueCount: unpaidCountByRoomNum[roomNum] ?? 0,
        openLogCount: openLogsByRoomNum[roomNum] ?? 0,
        openIncidentCount: openIncByRoomNum[roomNum] ?? 0,
      );
      floorMap.putIfAbsent(floor, () => []).add(node);
    }

    final sortedFloorNums = floorMap.keys.toList()..sort((a, b) => b.compareTo(a));
    final tiers = <TwinFloorTier>[];
    int totalRooms = 0, totalBeds = 0, totalVacant = 0, totalVacating = 0, totalIssues = 0;
    double totalUnpaid = 0;

    for (final f in sortedFloorNums) {
      final list = floorMap[f]!
        ..sort((a, b) => a.roomNumber.compareTo(b.roomNumber));
      final tier = TwinFloorTier(floorNumber: f, rooms: list);
      tiers.add(tier);
      totalRooms += list.length;
      totalBeds += tier.totalBeds;
      totalVacant += tier.vacantBeds;
      totalVacating += tier.vacatingBeds;
      totalUnpaid += tier.unpaidDueTotal;
      totalIssues += tier.openIssuesTotal;
    }

    return BuildingTwinModel(
      propertyName: propertyName,
      floorsTopDown: tiers,
      totalRooms: totalRooms,
      totalBeds: totalBeds,
      totalVacant: totalVacant,
      totalVacating: totalVacating,
      totalUnpaidDues: totalUnpaid,
      totalOpenIssues: totalIssues,
    );
  }
}
