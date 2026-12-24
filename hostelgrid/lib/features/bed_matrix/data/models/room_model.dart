import '../../domain/entities/bed.dart';
import '../../domain/entities/room.dart';
import 'bed_model.dart';

class RoomModel extends Room {
  const RoomModel({
    required super.id,
    required super.floorNumber,
    required super.roomNumber,
    required super.sharingType,
    required super.monthlyRent,
    super.isAc = false,
    super.beds = const [],
  });

  factory RoomModel.fromMap(Map<String, dynamic> map, [List<Bed> beds = const []]) {
    return RoomModel(
      id: map['id'] as String,
      floorNumber: (map['floor_number'] as num).toInt(),
      roomNumber: map['room_number'] as String,
      sharingType: (map['sharing_type'] as num).toInt(),
      monthlyRent: (map['monthly_rent'] as num).toDouble(),
      isAc: (map['is_ac'] as int? ?? 0) == 1,
      beds: beds,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'floor_number': floorNumber,
      'room_number': roomNumber,
      'sharing_type': sharingType,
      'monthly_rent': monthlyRent,
      'is_ac': isAc ? 1 : 0,
    };
  }

  factory RoomModel.fromEntity(Room entity) {
    return RoomModel(
      id: entity.id,
      floorNumber: entity.floorNumber,
      roomNumber: entity.roomNumber,
      sharingType: entity.sharingType,
      monthlyRent: entity.monthlyRent,
      isAc: entity.isAc,
      beds: entity.beds.map((b) => BedModel.fromEntity(b)).toList(),
    );
  }
}
