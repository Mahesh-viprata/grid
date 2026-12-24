import 'package:equatable/equatable.dart';
import 'bed.dart';

class Room extends Equatable {
  final String id;
  final int floorNumber;
  final String roomNumber;
  final int sharingType;
  final double monthlyRent;
  final bool isAc;
  final List<Bed> beds;

  const Room({
    required this.id,
    required this.floorNumber,
    required this.roomNumber,
    required this.sharingType,
    required this.monthlyRent,
    this.isAc = false,
    this.beds = const [],
  });

  Room copyWith({
    String? id,
    int? floorNumber,
    String? roomNumber,
    int? sharingType,
    double? monthlyRent,
    bool? isAc,
    List<Bed>? beds,
  }) {
    return Room(
      id: id ?? this.id,
      floorNumber: floorNumber ?? this.floorNumber,
      roomNumber: roomNumber ?? this.roomNumber,
      sharingType: sharingType ?? this.sharingType,
      monthlyRent: monthlyRent ?? this.monthlyRent,
      isAc: isAc ?? this.isAc,
      beds: beds ?? this.beds,
    );
  }

  @override
  List<Object?> get props => [
    id,
    floorNumber,
    roomNumber,
    sharingType,
    monthlyRent,
    isAc,
    beds,
  ];
}
