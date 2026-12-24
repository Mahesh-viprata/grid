import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/room.dart';
import '../repositories/room_bed_repository.dart';

class GetRoomsWithBedsUseCase {
  final RoomBedRepository repository;

  GetRoomsWithBedsUseCase(this.repository);

  Future<Either<Failure, List<Room>>> call() async {
    return await repository.getRoomsWithBeds();
  }
}
