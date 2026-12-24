import 'package:equatable/equatable.dart';

class DashboardFloorSummary extends Equatable {
  final int floorNumber;
  final String label;
  final int roomCount;
  final int totalBeds;
  final int occupiedBeds;
  final int vacantBeds;
  final int vacatingBeds;

  const DashboardFloorSummary({
    required this.floorNumber,
    required this.label,
    required this.roomCount,
    required this.totalBeds,
    required this.occupiedBeds,
    required this.vacantBeds,
    required this.vacatingBeds,
  });

  @override
  List<Object?> get props => [
        floorNumber,
        label,
        roomCount,
        totalBeds,
        occupiedBeds,
        vacantBeds,
        vacatingBeds,
      ];
}

class DashboardActivityItem extends Equatable {
  final String type; // payment | refund | admission | incident
  final String title;
  final String subtitle;
  final double amount;
  final String date;
  final String route;

  const DashboardActivityItem({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.amount,
    required this.date,
    required this.route,
  });

  @override
  List<Object?> get props => [type, title, subtitle, amount, date, route];
}

class DashboardMetrics extends Equatable {
  final int totalBeds;
  final int occupiedBeds;
  final int availableBeds; // Vacant
  final int vacatingBeds;
  final int holdBeds; // Advance Hold
  final double occupancyRate;
  final double pendingDuesSum;
  final int unpaidBillsCount;
  final String propertyName;
  final List<DashboardFloorSummary> floorSummaries;
  final List<DashboardActivityItem> recentActivity;
  final int ptpDueToday;
  final int arrivalsToday;
  final int exitsSoon;
  final int overdueReminders;

  const DashboardMetrics({
    required this.totalBeds,
    required this.occupiedBeds,
    required this.availableBeds,
    this.vacatingBeds = 0,
    this.holdBeds = 0,
    required this.occupancyRate,
    required this.pendingDuesSum,
    this.unpaidBillsCount = 0,
    required this.propertyName,
    this.floorSummaries = const [],
    this.recentActivity = const [],
    this.ptpDueToday = 0,
    this.arrivalsToday = 0,
    this.exitsSoon = 0,
    this.overdueReminders = 0,
  });

  @override
  List<Object?> get props => [
        totalBeds,
        occupiedBeds,
        availableBeds,
        vacatingBeds,
        holdBeds,
        occupancyRate,
        pendingDuesSum,
        unpaidBillsCount,
        propertyName,
        floorSummaries,
        recentActivity,
        ptpDueToday,
        arrivalsToday,
        exitsSoon,
        overdueReminders,
      ];
}
