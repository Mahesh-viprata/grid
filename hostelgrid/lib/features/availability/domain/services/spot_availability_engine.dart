import '../entities/spot_availability_item.dart';

class SpotAvailabilityResult {
  final int totalImmediateVacant;
  final int totalVacatingSoon;
  final Map<int, int> sharingCounts;
  final Map<int, int> matchingSharingCounts;
  final List<SpotAvailabilityItem> items;

  const SpotAvailabilityResult({
    required this.totalImmediateVacant,
    required this.totalVacatingSoon,
    required this.sharingCounts,
    this.matchingSharingCounts = const {},
    required this.items,
  });

  int get totalAvailable => totalImmediateVacant + totalVacatingSoon;
}

class SpotAvailabilityEngine {
  static SpotAvailabilityResult evaluate({
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> rooms,
    required List<Map<String, dynamic>> residents,
    required DateTime targetDate,
    int? sharingTypeFilter,
    int? floorFilter,
    DateTime? today,
  }) {
    final now = today ?? DateTime.now();
    final todayClean = DateTime(now.year, now.month, now.day);
    final targetClean = DateTime(targetDate.year, targetDate.month, targetDate.day);

    // Map rooms by ID for fast O(1) lookup
    final roomMap = <String, Map<String, dynamic>>{};
    for (final room in rooms) {
      final id = (room['id'] as String? ?? '').trim();
      if (id.isNotEmpty) {
        roomMap[id] = room;
      }
    }

    // Map residents by ID
    final residentMap = <String, Map<String, dynamic>>{};
    for (final res in residents) {
      final id = (res['id'] as String? ?? '').trim();
      if (id.isNotEmpty) {
        residentMap[id] = res;
      }
    }

    // Group active residents by roomId to extract roommate compatibility info
    final roomResidentsMap = <String, List<RoommateInfo>>{};
    for (final bed in beds) {
      final rId = (bed['resident_id'] as String? ?? '').trim();
      final roomId = (bed['room_id'] as String? ?? '').trim();
      final bLabel = (bed['bed_label'] as String? ?? '').trim();
      final s = (bed['status'] as String? ?? '').toLowerCase().trim();

      if (rId.isNotEmpty && (s == 'occupied' || s == 'vacating')) {
        final res = residentMap[rId];
        if (res != null) {
          final info = RoommateInfo(
            residentId: rId,
            name: res['name'] as String? ?? 'Resident',
            occupation: res['occupation'] as String? ?? '',
            company: res['company'] as String? ?? '',
            bedLabel: bLabel,
          );
          roomResidentsMap.putIfAbsent(roomId, () => []).add(info);
        }
      }
    }

    // Calculate sharing counts for currently vacant beds + eligible vacating beds
    final sharingCounts = <int, int>{};
    final matchingSharingCounts = <int, int>{};
    for (final bed in beds) {
      final s = (bed['status'] as String? ?? '').toLowerCase().trim();
      final rId = (bed['resident_id'] as String? ?? '').trim();
      final roomId = (bed['room_id'] as String? ?? '').trim();
      final room = roomMap[roomId];
      if (room == null) continue;
      final fl = (room['floor_number'] as num?)?.toInt() ?? 1;
      if (floorFilter != null && fl != floorFilter) continue;
      final sh = (room['sharing_type'] as num?)?.toInt() ?? 2;

      if ((s == 'available' || s == 'vacant') && rId.isEmpty) {
        sharingCounts[sh] = (sharingCounts[sh] ?? 0) + 1;
        matchingSharingCounts[sh] = (matchingSharingCounts[sh] ?? 0) + 1;
      } else if (s == 'vacating' && rId.isNotEmpty) {
        final resident = residentMap[rId];
        final depDate = DateTime.tryParse(resident?['departure_date'] as String? ?? '');
        if (depDate != null) {
          final depClean = DateTime(depDate.year, depDate.month, depDate.day);
          final isEligible = targetClean.isAfter(todayClean)
              ? !depClean.isAfter(targetClean)
              : depClean.difference(todayClean).inDays <= 30;
          if (isEligible) {
            matchingSharingCounts[sh] = (matchingSharingCounts[sh] ?? 0) + 1;
          }
        }
      }
    }

    final List<SpotAvailabilityItem> immediateList = [];
    final List<SpotAvailabilityItem> vacatingList = [];

    for (final bed in beds) {
      final bedId = (bed['id'] as String? ?? '').trim();
      final bedLabel = (bed['bed_label'] as String? ?? '').trim();
      final roomId = (bed['room_id'] as String? ?? '').trim();
      final statusStr = (bed['status'] as String? ?? '').toLowerCase().trim();
      final residentId = (bed['resident_id'] as String? ?? '').trim();

      final room = roomMap[roomId];
      if (room == null) continue;

      final floor = (room['floor_number'] as num?)?.toInt() ?? 1;
      final roomNum = (room['room_number'] as String? ?? '').trim();
      final sharing = (room['sharing_type'] as num?)?.toInt() ?? 2;
      final rent = (room['monthly_rent'] as num?)?.toDouble() ?? 0.0;
      final isAc = (room['is_ac'] as num?)?.toInt() == 1;

      // Apply floor and sharing filters
      if (floorFilter != null && floor != floorFilter) continue;
      if (sharingTypeFilter != null && sharing != sharingTypeFilter) continue;

      // Other roommates in the room
      final allInRoom = roomResidentsMap[roomId] ?? const [];
      final roommates = allInRoom.where((r) => r.residentId != residentId).toList();

      // Case 1: Immediately Vacant Bed
      if ((statusStr == 'available' || statusStr == 'vacant') && residentId.isEmpty) {
        immediateList.add(SpotAvailabilityItem(
          bedId: bedId,
          bedLabel: bedLabel,
          roomId: roomId,
          roomNumber: roomNum,
          floorNumber: floor,
          sharingType: sharing,
          monthlyRent: rent,
          isAc: isAc,
          status: AvailabilityStatus.vacantNow,
          roommates: roommates,
        ));
      }
      // Case 2: Vacating Bed in Pipeline
      else if (statusStr == 'vacating' && residentId.isNotEmpty) {
        final resident = residentMap[residentId];
        final depDateStr = resident?['departure_date'] as String? ?? '';
        final depDate = DateTime.tryParse(depDateStr);

        if (depDate != null) {
          final depClean = DateTime(depDate.year, depDate.month, depDate.day);
          // Only show if bed becomes free on or before requested target move-in date
          // (or if targetDate is today, show departures within next 30 days)
          final isEligible = targetClean.isAfter(todayClean)
              ? !depClean.isAfter(targetClean) // depClean <= targetClean
              : depClean.difference(todayClean).inDays <= 30;

          if (isEligible) {
            final daysRemaining = depClean.difference(todayClean).inDays;
            vacatingList.add(SpotAvailabilityItem(
              bedId: bedId,
              bedLabel: bedLabel,
              roomId: roomId,
              roomNumber: roomNum,
              floorNumber: floor,
              sharingType: sharing,
              monthlyRent: rent,
              isAc: isAc,
              status: AvailabilityStatus.vacatingSoon,
              vacatingResidentId: residentId,
              vacatingResidentName: resident?['name'] as String? ?? 'Resident',
              vacatingResidentPhone: resident?['phone'] as String? ?? '',
              departureDate: depClean,
              daysRemaining: daysRemaining,
              roommates: roommates,
            ));
          }
        }
      }
    }

    // Sort immediate list by floor, room, bed
    immediateList.sort((a, b) {
      if (a.floorNumber != b.floorNumber) return a.floorNumber.compareTo(b.floorNumber);
      if (a.roomNumber != b.roomNumber) return a.roomNumber.compareTo(b.roomNumber);
      return a.bedLabel.compareTo(b.bedLabel);
    });

    // Sort vacating list by earliest departure date, then floor, room, bed
    vacatingList.sort((a, b) {
      final dA = a.departureDate ?? DateTime(2099);
      final dB = b.departureDate ?? DateTime(2099);
      final cmp = dA.compareTo(dB);
      if (cmp != 0) return cmp;
      if (a.floorNumber != b.floorNumber) return a.floorNumber.compareTo(b.floorNumber);
      return a.roomNumber.compareTo(b.roomNumber);
    });

    final allItems = [...immediateList, ...vacatingList];

    return SpotAvailabilityResult(
      totalImmediateVacant: immediateList.length,
      totalVacatingSoon: vacatingList.length,
      sharingCounts: sharingCounts,
      matchingSharingCounts: matchingSharingCounts,
      items: allItems,
    );
  }
}
