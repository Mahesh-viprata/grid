import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/room.dart';

abstract class RoomBedRepository {
  Future<Either<Failure, List<Room>>> getRoomsWithBeds();
  Future<Either<Failure, void>> updateBedStatus(String bedId, String newStatus);
}
