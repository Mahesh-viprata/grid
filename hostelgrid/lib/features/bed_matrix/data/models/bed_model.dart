import '../../../../core/utils/rent_cycle.dart';
import '../../domain/entities/bed.dart';

class BedModel extends Bed {
  const BedModel({
    required super.id,
    required super.roomId,
    required super.bedLabel,
    required super.status,
    super.residentId,
    super.residentName,
    super.residentWorkplace,
    super.residentPhone,
    super.residentJoinDate,
    super.monthlyRent,
    super.ptpDate,
    super.ptpNotes,
    super.holdName,
    super.holdPhone,
    super.holdDate,
    super.holdToken,
    super.holdNotes,
    super.balanceDue,
    super.paymentSummary,
    super.departureDate,
  });

  factory BedModel.fromMap(
    Map<String, dynamic> map, [
    String? residentName,
    String? residentWorkplace,
    String? residentPhone,
    double? balanceDue,
    String? residentJoinDate,
    double? monthlyRent,
    String? ptpDate,
    String? ptpNotes,
    RentPaymentSummary? paymentSummary,
    String? departureDate,
  ]) {
    return BedModel(
      id: map['id'] as String,
      roomId: map['room_id'] as String,
      bedLabel: map['bed_label'] as String,
      status: map['status'] as String,
      residentId: map['resident_id'] as String?,
      residentName: residentName ?? map['resident_name'] as String?,
      residentWorkplace: residentWorkplace ?? map['workplace'] as String?,
      residentPhone: residentPhone ?? map['phone'] as String?,
      residentJoinDate: residentJoinDate ?? map['admission_date'] as String? ?? map['joining_date'] as String?,
      monthlyRent: monthlyRent ?? (map['monthly_rent'] as num?)?.toDouble() ?? (map['rent_amount'] as num?)?.toDouble(),
      ptpDate: ptpDate ?? map['ptp_date'] as String?,
      ptpNotes: ptpNotes ?? map['ptp_notes'] as String?,
      holdName: map['hold_name'] as String?,
      holdPhone: map['hold_phone'] as String?,
      holdDate: map['hold_date'] as String?,
      holdToken: (map['hold_token'] as num?)?.toDouble(),
      holdNotes: map['hold_notes'] as String?,
      balanceDue: balanceDue ?? (map['balance_due'] as num?)?.toDouble(),
      paymentSummary: paymentSummary,
      departureDate: (departureDate ?? '').isEmpty ? null : departureDate,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'room_id': roomId,
      'bed_label': bedLabel,
      'status': status,
      'resident_id': residentId,
      'hold_name': holdName,
      'hold_phone': holdPhone,
      'hold_date': holdDate,
      'hold_token': holdToken,
      'hold_notes': holdNotes,
    };
  }

  factory BedModel.fromEntity(Bed entity) {
    return BedModel(
      id: entity.id,
      roomId: entity.roomId,
      bedLabel: entity.bedLabel,
      status: entity.status,
      residentId: entity.residentId,
      residentName: entity.residentName,
      residentWorkplace: entity.residentWorkplace,
      residentPhone: entity.residentPhone,
      residentJoinDate: entity.residentJoinDate,
      monthlyRent: entity.monthlyRent,
      ptpDate: entity.ptpDate,
      ptpNotes: entity.ptpNotes,
      holdName: entity.holdName,
      holdPhone: entity.holdPhone,
      holdDate: entity.holdDate,
      holdToken: entity.holdToken,
      holdNotes: entity.holdNotes,
      balanceDue: entity.balanceDue,
      paymentSummary: entity.paymentSummary,
      departureDate: entity.departureDate,
    );
  }
}
