import 'package:equatable/equatable.dart';
import '../../../../core/utils/rent_cycle.dart';

class Bed extends Equatable {
  final String id;
  final String roomId;
  final String bedLabel;
  final String status;
  final String? residentId;
  final String? residentName;
  final String? residentWorkplace;
  final String? residentPhone;
  final String? residentJoinDate;
  final double? monthlyRent;
  final String? ptpDate;
  final String? ptpNotes;
  final String? holdName;
  final String? holdPhone;
  final String? holdDate;
  final double? holdToken;
  final String? holdNotes;
  final double? balanceDue;
  final RentPaymentSummary? paymentSummary;

  /// Expected departure date (yyyy-MM-dd) of the current resident, set when a
  /// vacating notice is started.
  final String? departureDate;

  bool get hasDue => (balanceDue ?? 0.0) > 0;

  /// True only while a promise-to-pay is still in the future. Once the promised
  /// date/time passes (or the text is not a real date) the alert comes back,
  /// exactly like the Dues page which shows the promise as missed.
  bool get isPtpSnoozed => isPtpSnoozedAt(DateTime.now());

  bool isPtpSnoozedAt(DateTime now) {
    final raw = ptpDate?.trim() ?? '';
    if (raw.isEmpty) return false;
    final when = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (when == null) return false;
    // A date without a time promises payment by the end of that day.
    final expiry = raw.length <= 10 ? DateTime(when.year, when.month, when.day + 1) : when;
    return expiry.isAfter(now);
  }

  bool get hasDueAlert => hasDue && !isPtpSnoozed;
  bool get isVacating => status.toLowerCase() == 'vacating';
  bool get isOccupied => status.toLowerCase() == 'occupied';
  bool get isVacant => status.toLowerCase() == 'available' || status.toLowerCase() == 'vacant';
  bool get isHold =>
      status.toLowerCase() == 'reserved' ||
      status.toLowerCase() == 'hold' ||
      status.toLowerCase() == 'advance hold' ||
      status.toLowerCase() == 'advance' ||
      (holdName != null && holdName!.isNotEmpty);

  /// A vacating bed that already has the next tenant reserved against it.
  bool get hasNextBooking => isVacating && (holdName ?? '').trim().isNotEmpty;

  const Bed({
    required this.id,
    required this.roomId,
    required this.bedLabel,
    required this.status,
    this.residentId,
    this.residentName,
    this.residentWorkplace,
    this.residentPhone,
    this.residentJoinDate,
    this.monthlyRent,
    this.ptpDate,
    this.ptpNotes,
    this.holdName,
    this.holdPhone,
    this.holdDate,
    this.holdToken,
    this.holdNotes,
    this.balanceDue,
    this.paymentSummary,
    this.departureDate,
  });

  Bed copyWith({
    String? id,
    String? roomId,
    String? bedLabel,
    String? status,
    String? residentId,
    String? residentName,
    String? residentWorkplace,
    String? residentPhone,
    String? residentJoinDate,
    double? monthlyRent,
    String? ptpDate,
    String? ptpNotes,
    String? holdName,
    String? holdPhone,
    String? holdDate,
    double? holdToken,
    String? holdNotes,
    double? balanceDue,
    RentPaymentSummary? paymentSummary,
    String? departureDate,
  }) {
    return Bed(
      id: id ?? this.id,
      roomId: roomId ?? this.roomId,
      bedLabel: bedLabel ?? this.bedLabel,
      status: status ?? this.status,
      residentId: residentId ?? this.residentId,
      residentName: residentName ?? this.residentName,
      residentWorkplace: residentWorkplace ?? this.residentWorkplace,
      residentPhone: residentPhone ?? this.residentPhone,
      residentJoinDate: residentJoinDate ?? this.residentJoinDate,
      monthlyRent: monthlyRent ?? this.monthlyRent,
      ptpDate: ptpDate ?? this.ptpDate,
      ptpNotes: ptpNotes ?? this.ptpNotes,
      holdName: holdName ?? this.holdName,
      holdPhone: holdPhone ?? this.holdPhone,
      holdDate: holdDate ?? this.holdDate,
      holdToken: holdToken ?? this.holdToken,
      holdNotes: holdNotes ?? this.holdNotes,
      balanceDue: balanceDue ?? this.balanceDue,
      paymentSummary: paymentSummary ?? this.paymentSummary,
      departureDate: departureDate ?? this.departureDate,
    );
  }

  @override
  List<Object?> get props => [
    id,
    roomId,
    bedLabel,
    status,
    residentId,
    residentName,
    residentWorkplace,
    residentPhone,
    residentJoinDate,
    monthlyRent,
    ptpDate,
    ptpNotes,
    holdName,
    holdPhone,
    holdDate,
    holdToken,
    holdNotes,
    balanceDue,
    departureDate,
    paymentSummary?.paidThrough,
    paymentSummary?.lastPaidAmount,
    paymentSummary?.lastDiscount,
    paymentSummary?.balanceFrom,
    paymentSummary?.isPartPaid,
  ];
}
