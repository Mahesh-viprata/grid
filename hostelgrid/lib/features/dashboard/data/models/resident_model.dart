import '../../domain/entities/resident.dart';

class ResidentModel extends Resident {
  const ResidentModel({
    required super.id,
    required super.name,
    required super.phone,
    super.bedId,
    super.roomId,
    required super.admissionDate,
    required super.monthlyRent,
    required super.securityDeposit,
    super.balanceDue = 0.0,
    super.fatherName,
    super.emergencyPhone,
    super.permanentAddress,
    super.workplace,
  });

  factory ResidentModel.fromMap(Map<String, dynamic> map) {
    return ResidentModel(
      id: map['id'] as String,
      name: map['name'] as String,
      phone: map['phone'] as String,
      bedId: map['bed_id'] as String?,
      roomId: map['room_id'] as String?,
      admissionDate: map['admission_date'] as String,
      monthlyRent: (map['monthly_rent'] as num).toDouble(),
      securityDeposit: (map['security_deposit'] as num).toDouble(),
      balanceDue: (map['balance_due'] as num?)?.toDouble() ?? 0.0,
      fatherName: map['father_name'] as String?,
      emergencyPhone: map['emergency_phone'] as String?,
      permanentAddress: map['permanent_address'] as String?,
      workplace: map['workplace'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'bed_id': bedId,
      'room_id': roomId,
      'admission_date': admissionDate,
      'monthly_rent': monthlyRent,
      'security_deposit': securityDeposit,
      'balance_due': balanceDue,
      'father_name': fatherName,
      'emergency_phone': emergencyPhone,
      'permanent_address': permanentAddress,
      'workplace': workplace,
    };
  }

  factory ResidentModel.fromEntity(Resident entity) {
    return ResidentModel(
      id: entity.id,
      name: entity.name,
      phone: entity.phone,
      bedId: entity.bedId,
      roomId: entity.roomId,
      admissionDate: entity.admissionDate,
      monthlyRent: entity.monthlyRent,
      securityDeposit: entity.securityDeposit,
      balanceDue: entity.balanceDue,
      fatherName: entity.fatherName,
      emergencyPhone: entity.emergencyPhone,
      permanentAddress: entity.permanentAddress,
      workplace: entity.workplace,
    );
  }
}
