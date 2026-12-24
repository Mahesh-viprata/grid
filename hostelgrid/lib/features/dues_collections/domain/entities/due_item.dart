import 'package:equatable/equatable.dart';

class DueItem extends Equatable {
  final String id;
  final String residentId;
  final String residentName;
  final String roomNumber;
  final String bedLabel;
  final double amount;
  final String dueDate;
  final String status;
  final String? paidDate;
  final String? residentPhone;
  final String? ptpDate;
  final String? ptpNotes;
  final String? paymentMode;
  final String? startDate;
  final String? endDate;
  final String? billType;
  final String? monthLabel;
  final int? stayDays;
  final double? dailyRate;
  final double? discount;
  final String? notes;

  const DueItem({
    required this.id,
    required this.residentId,
    required this.residentName,
    required this.roomNumber,
    required this.bedLabel,
    required this.amount,
    required this.dueDate,
    required this.status,
    this.paidDate,
    this.residentPhone,
    this.ptpDate,
    this.ptpNotes,
    this.paymentMode,
    this.startDate,
    this.endDate,
    this.billType,
    this.monthLabel,
    this.stayDays,
    this.dailyRate,
    this.discount,
    this.notes,
  });

  DueItem copyWith({
    String? id,
    String? residentId,
    String? residentName,
    String? roomNumber,
    String? bedLabel,
    double? amount,
    String? dueDate,
    String? status,
    String? paidDate,
    String? residentPhone,
    String? ptpDate,
    String? ptpNotes,
    String? paymentMode,
    String? startDate,
    String? endDate,
    String? billType,
    String? monthLabel,
    int? stayDays,
    double? dailyRate,
    double? discount,
    String? notes,
  }) {
    return DueItem(
      id: id ?? this.id,
      residentId: residentId ?? this.residentId,
      residentName: residentName ?? this.residentName,
      roomNumber: roomNumber ?? this.roomNumber,
      bedLabel: bedLabel ?? this.bedLabel,
      amount: amount ?? this.amount,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      paidDate: paidDate ?? this.paidDate,
      residentPhone: residentPhone ?? this.residentPhone,
      ptpDate: ptpDate ?? this.ptpDate,
      ptpNotes: ptpNotes ?? this.ptpNotes,
      paymentMode: paymentMode ?? this.paymentMode,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      billType: billType ?? this.billType,
      monthLabel: monthLabel ?? this.monthLabel,
      stayDays: stayDays ?? this.stayDays,
      dailyRate: dailyRate ?? this.dailyRate,
      discount: discount ?? this.discount,
      notes: notes ?? this.notes,
    );
  }

  @override
  List<Object?> get props => [
    id,
    residentId,
    residentName,
    roomNumber,
    bedLabel,
    amount,
    dueDate,
    status,
    paidDate,
    residentPhone,
    ptpDate,
    ptpNotes,
    paymentMode,
    startDate,
    endDate,
    billType,
    monthLabel,
    stayDays,
    dailyRate,
    discount,
    notes,
  ];
}
