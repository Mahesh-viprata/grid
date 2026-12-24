import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../repositories/room_bed_repository.dart';

class UpdateBedStatusUseCase {
  final RoomBedRepository repository;

  UpdateBedStatusUseCase(this.repository);

  Future<Either<Failure, void>> call({
    required String bedId,
    required String newStatus,
  }) async {
    return await repository.updateBedStatus(bedId, newStatus);
  }
}
