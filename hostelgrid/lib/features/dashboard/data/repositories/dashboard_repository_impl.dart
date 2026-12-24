import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/database_service.dart';
import '../../../bed_matrix/domain/bed_status_policy.dart';
import '../../domain/entities/dashboard_metrics.dart';
import '../../domain/repositories/dashboard_repository.dart';
import '../../presentation/widgets/hg_today_focus_strip.dart';

class DashboardRepositoryImpl implements DashboardRepository {
  final DatabaseService databaseService;

  DashboardRepositoryImpl(this.databaseService);

  @override
  Future<Either<Failure, DashboardMetrics>> getMetrics() async {
    try {
      final beds = await databaseService.getBeds();
      final dues = await databaseService.getDues();
      final properties = await databaseService.getProperties();
      final rawFloors = await databaseService.getDashboardFloorSummaries();
      final rawActivity = await databaseService.getRecentActivityFeed(limit: 5);
      final residents = await databaseService.getResidents();
      final userLogs = await databaseService.getUserLogs();
      final focusCounts = TodayFocusCounts.compute(
        dues: dues,
        beds: beds,
        residents: residents,
        userLogs: userLogs,
        today: databaseService.now(),
      );

      final totalBeds = beds.length;
      final occupiedBeds = beds.where((b) {
        final s = (b['status'] as String? ?? '').toLowerCase().trim();
        return s == 'occupied' ||
            (b['resident_id'] != null &&
                !BedStatusPolicy.isVacating(s) &&
                !BedStatusPolicy.isAdvanceHold(s));
      }).length;

      final availableBeds = beds.where((b) {
        final s = (b['status'] as String? ?? '').toLowerCase().trim();
        return (s == 'available' || s == 'vacant') && b['resident_id'] == null;
      }).length;

      final vacatingBeds = beds.where((b) {
        final s = (b['status'] as String? ?? '').toLowerCase().trim();
        return BedStatusPolicy.isVacating(s);
      }).length;

      final holdBeds = beds.where((b) {
        final s = (b['status'] as String? ?? '').toLowerCase().trim();
        return BedStatusPolicy.isAdvanceHold(s) || s == 'maintenance';
      }).length;

      final occupancyRate =
          totalBeds > 0 ? (occupiedBeds / totalBeds) * 100.0 : 0.0;

      double pendingDuesSum = 0.0;
      int unpaidBillsCount = 0;
      for (final due in dues) {
        final status = due['status'] as String? ?? '';
        if (status.toLowerCase() != 'paid') {
          final amt = (due['amount'] as num?)?.toDouble() ?? 0.0;
          pendingDuesSum += amt;
          unpaidBillsCount++;
        }
      }

      final propertyName = properties.isNotEmpty
          ? (properties.first['name'] as String? ?? 'My Hostel')
          : 'My Hostel';

      final floorSummaries = rawFloors
          .map(
            (f) => DashboardFloorSummary(
              floorNumber: (f['floor_number'] as num?)?.toInt() ?? 1,
              label: (f['floor_label'] as String?) ?? 'Floor 1',
              roomCount: (f['room_count'] as num?)?.toInt() ?? 0,
              totalBeds: (f['total_beds'] as num?)?.toInt() ?? 0,
              occupiedBeds: (f['occupied_beds'] as num?)?.toInt() ?? 0,
              vacantBeds: (f['vacant_beds'] as num?)?.toInt() ?? 0,
              vacatingBeds: (f['vacating_beds'] as num?)?.toInt() ?? 0,
            ),
          )
          .toList();

      final recentActivity = rawActivity
          .map(
            (a) => DashboardActivityItem(
              type: (a['type'] as String?) ?? 'payment',
              title: (a['title'] as String?) ?? '',
              subtitle: (a['subtitle'] as String?) ?? '',
              amount: (a['amount'] as num?)?.toDouble() ?? 0.0,
              date: (a['date'] as String?) ?? '',
              route: (a['route'] as String?) ?? '/',
            ),
          )
          .toList();

      return Right(
        DashboardMetrics(
          totalBeds: totalBeds,
          occupiedBeds: occupiedBeds,
          availableBeds: availableBeds,
          vacatingBeds: vacatingBeds,
          holdBeds: holdBeds,
          occupancyRate: occupancyRate,
          pendingDuesSum: pendingDuesSum,
          unpaidBillsCount: unpaidBillsCount,
          propertyName: propertyName,
          floorSummaries: floorSummaries,
          recentActivity: recentActivity,
          ptpDueToday: focusCounts.ptpDueToday,
          arrivalsToday: focusCounts.arrivalsToday,
          exitsSoon: focusCounts.exitsSoon,
          overdueReminders: focusCounts.overdueReminders,
        ),
      );
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
