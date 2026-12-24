import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/due_item.dart';
import '../repositories/dues_repository.dart';

class CreateCustomDueUseCase {
  final DuesRepository repository;
  CreateCustomDueUseCase(this.repository);

  Future<Either<Failure, void>> call(DueItem due) async {
    return await repository.createCustomDue(due);
  }
}
