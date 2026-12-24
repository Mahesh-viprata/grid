import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/utils/rent_cycle.dart';
import '../models/bed_model.dart';
import '../models/room_model.dart';
import '../../domain/entities/room.dart';
import '../../domain/repositories/room_bed_repository.dart';

class RoomBedRepositoryImpl implements RoomBedRepository {
  final DatabaseService databaseService;

  RoomBedRepositoryImpl(this.databaseService);

  @override
  Future<Either<Failure, List<Room>>> getRoomsWithBeds() async {
    try {
      final roomRows = await databaseService.getRooms();
      final bedRows = await databaseService.getBeds();
      final residentRows = await databaseService.getResidents();
      final duesRows = await databaseService.getDues();

      final Map<String, String> residentNames = {
        for (final res in residentRows)
          res['id'] as String: res['name'] as String,
      };
      final Map<String, String> residentWorkplaces = {
        for (final res in residentRows)
          res['id'] as String: (res['workplace'] as String? ?? ''),
      };
      final Map<String, String> residentPhones = {
        for (final res in residentRows)
          res['id'] as String: (res['phone'] as String? ?? ''),
      };
      final Map<String, double> residentBalances = {
        for (final res in residentRows)
          res['id'] as String: ((res['balance_due'] as num?)?.toDouble() ?? 0.0),
      };
      final Map<String, String> residentJoinDates = {
        for (final res in residentRows)
          res['id'] as String: (res['admission_date'] as String? ?? res['joining_date'] as String? ?? ''),
      };
      final Map<String, double> residentRents = {
        for (final res in residentRows)
          res['id'] as String: ((res['monthly_rent'] ?? res['rent_amount'] as num?)?.toDouble() ?? 0.0),
      };
      final Map<String, String> residentDepartures = {
        for (final res in residentRows)
          res['id'] as String: (res['departure_date'] as String? ?? ''),
      };

      // Extract active PTP promises from dues
      final Map<String, String> residentPtpDates = {};
      final Map<String, String> residentPtpNotes = {};
      for (final due in duesRows) {
        final resId = due['resident_id'] as String?;
        final ptp = due['ptp_date'] as String?;
        if (resId != null && ptp != null && ptp.isNotEmpty && (due['status'] != 'paid')) {
          residentPtpDates[resId] = ptp;
          residentPtpNotes[resId] = due['ptp_notes'] as String? ?? '';
        }
      }

      // Payment summary (paid-through / discount / balance start) per resident
      final Map<String, List<Map<String, dynamic>>> duesByResident = {};
      for (final due in duesRows) {
        final resId = due['resident_id'] as String?;
        if (resId == null) continue;
        (duesByResident[resId] ??= []).add(due);
      }
      final Map<String, RentPaymentSummary> paymentSummaries = {
        for (final e in duesByResident.entries) e.key: RentPaymentSummary.fromDues(e.value),
      };

      final List<Room> rooms = [];
      for (final r in roomRows) {
        final roomId = r['id'] as String;
        final sharingType = (r['sharing_type'] as num).toInt();

        // 1. Deduplicate by bed_label, preserving occupied bed if duplicate exists
        final rawRoomBeds = bedRows.where((b) => b['room_id'] == roomId).toList();
        final Map<String, Map<String, dynamic>> dedupedMap = {};
        for (final b in rawRoomBeds) {
          final label = b['bed_label'] as String;
          if (!dedupedMap.containsKey(label) || (b['resident_id'] != null)) {
            dedupedMap[label] = b;
          }
        }

        // 2. Sort by label so 101-A precedes 101-B
        final sortedBeds = dedupedMap.values.toList()
          ..sort((a, b) => (a['bed_label'] as String).compareTo(b['bed_label'] as String));

        // 3. Enforce sharing_type: A 1-Share room has ONLY 1 bed (never shows extra 101-B)
        final selectedBeds = sortedBeds.take(sharingType).toList();

        final roomBeds = selectedBeds.map((b) {
          final resId = b['resident_id'] as String?;
          final resName = resId != null ? residentNames[resId] : null;
          final resWorkplace = resId != null ? residentWorkplaces[resId] : null;
          final resPhone = resId != null ? residentPhones[resId] : null;
          final resBalance = resId != null ? residentBalances[resId] : null;
          final resJoinDate = resId != null ? residentJoinDates[resId] : null;
          final resRent = resId != null ? residentRents[resId] : null;
          final ptpDate = resId != null ? residentPtpDates[resId] : null;
          final ptpNotes = resId != null ? residentPtpNotes[resId] : null;
          return BedModel.fromMap(
            b,
            resName,
            resWorkplace,
            resPhone,
            resBalance,
            resJoinDate,
            resRent,
            ptpDate,
            ptpNotes,
            resId != null ? paymentSummaries[resId] : null,
            resId != null ? residentDepartures[resId] : null,
          );
        }).toList();

        rooms.add(RoomModel.fromMap(r, roomBeds));
      }

      return Right(rooms);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> updateBedStatus(String bedId, String newStatus) async {
    try {
      await databaseService.updateBedStatus(bedId, newStatus);
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
