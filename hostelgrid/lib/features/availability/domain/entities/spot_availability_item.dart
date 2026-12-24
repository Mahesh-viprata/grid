import 'package:equatable/equatable.dart';

enum AvailabilityStatus {
  vacantNow,
  vacatingSoon,
}

class RoommateInfo extends Equatable {
  final String residentId;
  final String name;
  final String occupation;
  final String company;
  final String bedLabel;

  const RoommateInfo({
    required this.residentId,
    required this.name,
    this.occupation = '',
    this.company = '',
    required this.bedLabel,
  });

  String get summary {
    if (occupation.isNotEmpty && company.isNotEmpty) {
      return '$name ($occupation @ $company)';
    } else if (occupation.isNotEmpty) {
      return '$name ($occupation)';
    }
    return name;
  }

  @override
  List<Object?> get props => [residentId, name, occupation, company, bedLabel];
}

class SpotAvailabilityItem extends Equatable {
  final String bedId;
  final String bedLabel;
  final String roomId;
  final String roomNumber;
  final int floorNumber;
  final int sharingType;
  final double monthlyRent;
  final bool isAc;
  final AvailabilityStatus status;
  final String? vacatingResidentId;
  final String? vacatingResidentName;
  final String? vacatingResidentPhone;
  final DateTime? departureDate;
  final int? daysRemaining;
  final List<RoommateInfo> roommates;

  const SpotAvailabilityItem({
    required this.bedId,
    required this.bedLabel,
    required this.roomId,
    required this.roomNumber,
    required this.floorNumber,
    required this.sharingType,
    required this.monthlyRent,
    this.isAc = false,
    required this.status,
    this.vacatingResidentId,
    this.vacatingResidentName,
    this.vacatingResidentPhone,
    this.departureDate,
    this.daysRemaining,
    this.roommates = const [],
  });

  bool get isVacantNow => status == AvailabilityStatus.vacantNow;
  bool get isVacatingSoon => status == AvailabilityStatus.vacatingSoon;

  @override
  List<Object?> get props => [
    bedId,
    bedLabel,
    roomId,
    roomNumber,
    floorNumber,
    sharingType,
    monthlyRent,
    isAc,
    status,
    vacatingResidentId,
    vacatingResidentName,
    vacatingResidentPhone,
    departureDate,
    daysRemaining,
    roommates,
  ];
}
