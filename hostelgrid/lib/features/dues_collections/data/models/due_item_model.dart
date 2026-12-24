import '../../domain/entities/due_item.dart';

class DueItemModel extends DueItem {
  const DueItemModel({
    required super.id,
    required super.residentId,
    required super.residentName,
    required super.roomNumber,
    required super.bedLabel,
    required super.amount,
    required super.dueDate,
    required super.status,
    super.paidDate,
    super.residentPhone,
    super.ptpDate,
    super.ptpNotes,
    super.paymentMode,
    super.startDate,
    super.endDate,
    super.billType,
    super.monthLabel,
    super.stayDays,
    super.dailyRate,
    super.discount,
    super.notes,
  });

  factory DueItemModel.fromMap(Map<String, dynamic> map, [String? residentPhone]) {
    return DueItemModel(
      id: map['id'] as String,
      residentId: map['resident_id'] as String,
      residentName: map['resident_name'] as String,
      roomNumber: map['room_number'] as String,
      bedLabel: map['bed_label'] as String,
      amount: (map['amount'] as num).toDouble(),
      dueDate: map['due_date'] as String,
      status: map['status'] as String,
      paidDate: map['paid_date'] as String?,
      residentPhone: residentPhone ?? (map['resident_phone'] as String?),
      ptpDate: map['ptp_date'] as String?,
      ptpNotes: map['ptp_notes'] as String?,
      paymentMode: map['payment_mode'] as String?,
      startDate: map['start_date'] as String?,
      endDate: map['end_date'] as String?,
      billType: map['bill_type'] as String?,
      monthLabel: map['month_label'] as String?,
      stayDays: (map['stay_days'] as num?)?.toInt(),
      dailyRate: (map['daily_rate'] as num?)?.toDouble(),
      discount: (map['discount'] as num?)?.toDouble(),
      notes: map['notes'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'resident_id': residentId,
      'resident_name': residentName,
      'room_number': roomNumber,
      'bed_label': bedLabel,
      'amount': amount,
      'due_date': dueDate,
      'status': status,
      'paid_date': paidDate,
      'ptp_date': ptpDate,
      'ptp_notes': ptpNotes,
      'payment_mode': paymentMode,
      'start_date': startDate,
      'end_date': endDate,
      'bill_type': billType,
      'month_label': monthLabel,
      'stay_days': stayDays,
      'daily_rate': dailyRate,
      'discount': discount,
      'notes': notes,
    };
  }

  factory DueItemModel.fromEntity(DueItem entity) {
    return DueItemModel(
      id: entity.id,
      residentId: entity.residentId,
      residentName: entity.residentName,
      roomNumber: entity.roomNumber,
      bedLabel: entity.bedLabel,
      amount: entity.amount,
      dueDate: entity.dueDate,
      status: entity.status,
      paidDate: entity.paidDate,
      residentPhone: entity.residentPhone,
      ptpDate: entity.ptpDate,
      ptpNotes: entity.ptpNotes,
      paymentMode: entity.paymentMode,
      startDate: entity.startDate,
      endDate: entity.endDate,
      billType: entity.billType,
      monthLabel: entity.monthLabel,
      stayDays: entity.stayDays,
      dailyRate: entity.dailyRate,
      discount: entity.discount,
      notes: entity.notes,
    );
  }
}
