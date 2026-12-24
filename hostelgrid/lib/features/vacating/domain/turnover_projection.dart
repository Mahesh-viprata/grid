import '../../../core/utils/app_date.dart';

/// Supported forecasting horizons for future turnover projection.
enum TurnoverHorizon {
  next7Days(7, 'Next 7 Days'),
  next15Days(15, 'Next 15 Days'),
  next30Days(30, 'Next 30 Days');

  final int days;
  final String label;
  const TurnoverHorizon(this.days, this.label);
}

/// An individual bed projected to become vacant due to a resident serving notice.
class VacatingForecastItem {
  final String residentId;
  final String residentName;
  final String residentPhone;
  final String bedId;
  final String bedLabel;
  final String roomId;
  final String roomNumber;
  final int? floorNumber;
  final DateTime departureDate;
  final int daysRemaining;
  final double monthlyRent;
  final double depositHeld;
  final double pendingDues;

  const VacatingForecastItem({
    required this.residentId,
    required this.residentName,
    required this.residentPhone,
    required this.bedId,
    required this.bedLabel,
    required this.roomId,
    required this.roomNumber,
    this.floorNumber,
    required this.departureDate,
    required this.daysRemaining,
    required this.monthlyRent,
    required this.depositHeld,
    required this.pendingDues,
  });

  String get formattedDepartureDate => AppDate.fromDateTime(departureDate);
}

/// An individual bed projected to be occupied due to an advance hold booking.
class MoveInForecastItem {
  final String bedId;
  final String bedLabel;
  final String roomId;
  final String roomNumber;
  final int? floorNumber;
  final String holdName;
  final String holdPhone;
  final DateTime expectedMoveInDate;
  final int daysUntilMoveIn;
  final double advanceAmount;
  final String? notes;

  const MoveInForecastItem({
    required this.bedId,
    required this.bedLabel,
    required this.roomId,
    required this.roomNumber,
    this.floorNumber,
    required this.holdName,
    required this.holdPhone,
    required this.expectedMoveInDate,
    required this.daysUntilMoveIn,
    required this.advanceAmount,
    this.notes,
  });

  String get formattedMoveInDate => AppDate.fromDateTime(expectedMoveInDate);
}

/// Complete turnover projection summary for a chosen time horizon.
class TurnoverProjection {
  final TurnoverHorizon horizon;
  final List<VacatingForecastItem> upcomingExits;
  final List<MoveInForecastItem> upcomingMoveIns;

  const TurnoverProjection({
    required this.horizon,
    required this.upcomingExits,
    required this.upcomingMoveIns,
  });

  /// Total beds freeing up within this window.
  int get exitsCount => upcomingExits.length;

  /// Total beds reserved for incoming residents within this window.
  int get moveInsCount => upcomingMoveIns.length;

  /// Net bed inventory change: positive means more beds becoming vacant,
  /// negative means more beds being occupied.
  int get netBedChange => exitsCount - moveInsCount;

  /// Total monthly rental revenue of vacating beds at risk if unallocated.
  double get monthlyRentAtRisk =>
      upcomingExits.fold(0.0, (sum, item) => sum + item.monthlyRent);

  /// Total advance token/deposit amounts secured for upcoming move-ins.
  double get advanceSecured =>
      upcomingMoveIns.fold(0.0, (sum, item) => sum + item.advanceAmount);

  /// Evaluates turnover projection from raw beds, residents, and rooms.
  static TurnoverProjection evaluate({
    required List<Map<String, dynamic>> beds,
    required List<Map<String, dynamic>> residents,
    required List<Map<String, dynamic>> rooms,
    TurnoverHorizon horizon = TurnoverHorizon.next15Days,
    DateTime? referenceDate,
  }) {
    final today = referenceDate ?? DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final cutoffDate = todayDate.add(Duration(days: horizon.days));

    final roomMap = <String, Map<String, dynamic>>{
      for (final r in rooms) (r['id'] as String? ?? ''): r,
    };

    final bedMap = <String, Map<String, dynamic>>{
      for (final b in beds) (b['id'] as String? ?? ''): b,
    };

    // 1. Identify Upcoming Exits (Vacating residents within cutoff)
    final exits = <VacatingForecastItem>[];
    for (final res in residents) {
      final resId = (res['id'] as String?) ?? '';
      final bedId = (res['bed_id'] as String?) ?? '';
      final bed = bedMap[bedId];
      final bedStatus = (bed?['status'] as String? ?? '').toLowerCase();

      // Only count if bed is actively marked vacating
      if (bedStatus != 'vacating') continue;

      final depDateStr = res['departure_date'] as String?;
      if (depDateStr == null || depDateStr.isEmpty) continue;

      final depDate = DateTime.tryParse(depDateStr);
      if (depDate == null) continue;

      final normalizedDepDate = DateTime(depDate.year, depDate.month, depDate.day);
      // Include departures between today and cutoffDate (inclusive)
      if (normalizedDepDate.isBefore(todayDate)) continue;
      if (normalizedDepDate.isAfter(cutoffDate)) continue;

      final roomId = (bed?['room_id'] as String?) ?? (res['room_id'] as String?) ?? '';
      final room = roomMap[roomId];
      final daysRem = normalizedDepDate.difference(todayDate).inDays;

      exits.add(VacatingForecastItem(
        residentId: resId,
        residentName: (res['name'] as String?) ?? 'Resident',
        residentPhone: (res['phone'] as String?) ?? '',
        bedId: bedId,
        bedLabel: (bed?['bed_label'] as String?) ?? 'Bed',
        roomId: roomId,
        roomNumber: (room?['room_number'] as String?) ?? 'Room',
        floorNumber: (room?['floor_number'] as num?)?.toInt(),
        departureDate: normalizedDepDate,
        daysRemaining: daysRem,
        monthlyRent: (res['monthly_rent'] as num?)?.toDouble() ?? 0.0,
        depositHeld: (res['security_deposit'] as num?)?.toDouble() ?? 0.0,
        pendingDues: (res['balance_due'] as num?)?.toDouble() ?? 0.0,
      ));
    }

    // Sort exits by departure date ascending (soonest departures first)
    exits.sort((a, b) => a.departureDate.compareTo(b.departureDate));

    // 2. Identify Upcoming Move-Ins (Advance Hold / Reserved beds, plus Vacating beds with a next-tenant reservation)
    final moveIns = <MoveInForecastItem>[];
    for (final bed in beds) {
      final status = (bed['status'] as String? ?? '').toLowerCase().trim();
      final holdName = (bed['hold_name'] as String? ?? '').trim();
      final isHold = status == 'advance hold' ||
          status == 'hold' ||
          status == 'reserved' ||
          (status == 'vacating' && holdName.isNotEmpty);
      if (!isHold) continue;

      final holdDateStr = bed['hold_date'] as String?;
      if (holdDateStr == null || holdDateStr.isEmpty) continue;

      final holdDate = DateTime.tryParse(holdDateStr);
      if (holdDate == null) continue;

      final normalizedHoldDate = DateTime(holdDate.year, holdDate.month, holdDate.day);
      if (normalizedHoldDate.isBefore(todayDate)) continue;
      if (normalizedHoldDate.isAfter(cutoffDate)) continue;

      final roomId = (bed['room_id'] as String?) ?? '';
      final room = roomMap[roomId];
      final daysUntil = normalizedHoldDate.difference(todayDate).inDays;

      moveIns.add(MoveInForecastItem(
        bedId: (bed['id'] as String?) ?? '',
        bedLabel: (bed['bed_label'] as String?) ?? 'Bed',
        roomId: roomId,
        roomNumber: (room?['room_number'] as String?) ?? 'Room',
        floorNumber: (room?['floor_number'] as num?)?.toInt(),
        holdName: (bed['hold_name'] as String?) ?? 'Prospective Resident',
        holdPhone: (bed['hold_phone'] as String?) ?? '',
        expectedMoveInDate: normalizedHoldDate,
        daysUntilMoveIn: daysUntil,
        advanceAmount: (bed['hold_token'] as num?)?.toDouble() ?? 0.0,
        notes: bed['hold_notes'] as String?,
      ));
    }

    // Sort move-ins by expected move-in date ascending
    moveIns.sort((a, b) => a.expectedMoveInDate.compareTo(b.expectedMoveInDate));

    return TurnoverProjection(
      horizon: horizon,
      upcomingExits: exits,
      upcomingMoveIns: moveIns,
    );
  }
}
