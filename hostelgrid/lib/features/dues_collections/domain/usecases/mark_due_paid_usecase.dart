import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../repositories/dues_repository.dart';

class MarkDuePaidUseCase {
  final DuesRepository repository;

  MarkDuePaidUseCase(this.repository);

  Future<Either<Failure, void>> call(String dueId) async {
    return await repository.markDuePaid(dueId);
  }
}
