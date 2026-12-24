import 'package:equatable/equatable.dart';

class Resident extends Equatable {
  final String id;
  final String name;
  final String phone;
  final String? bedId;
  final String? roomId;
  final String admissionDate;
  final double monthlyRent;
  final double securityDeposit;
  final double balanceDue;
  final String? fatherName;
  final String? emergencyPhone;
  final String? permanentAddress;
  final String? workplace;

  const Resident({
    required this.id,
    required this.name,
    required this.phone,
    this.bedId,
    this.roomId,
    required this.admissionDate,
    required this.monthlyRent,
    required this.securityDeposit,
    this.balanceDue = 0.0,
    this.fatherName,
    this.emergencyPhone,
    this.permanentAddress,
    this.workplace,
  });

  Resident copyWith({
    String? id,
    String? name,
    String? phone,
    String? bedId,
    String? roomId,
    String? admissionDate,
    double? monthlyRent,
    double? securityDeposit,
    double? balanceDue,
    String? fatherName,
    String? emergencyPhone,
    String? permanentAddress,
    String? workplace,
  }) {
    return Resident(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      bedId: bedId ?? this.bedId,
      roomId: roomId ?? this.roomId,
      admissionDate: admissionDate ?? this.admissionDate,
      monthlyRent: monthlyRent ?? this.monthlyRent,
      securityDeposit: securityDeposit ?? this.securityDeposit,
      balanceDue: balanceDue ?? this.balanceDue,
      fatherName: fatherName ?? this.fatherName,
      emergencyPhone: emergencyPhone ?? this.emergencyPhone,
      permanentAddress: permanentAddress ?? this.permanentAddress,
      workplace: workplace ?? this.workplace,
    );
  }

  @override
  List<Object?> get props => [
    id,
    name,
    phone,
    bedId,
    roomId,
    admissionDate,
    monthlyRent,
    securityDeposit,
    balanceDue,
    fatherName,
    emergencyPhone,
    permanentAddress,
    workplace,
  ];
}
