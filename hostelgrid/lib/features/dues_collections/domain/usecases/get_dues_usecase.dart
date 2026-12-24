import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/due_item.dart';
import '../repositories/dues_repository.dart';

class GetDuesUseCase {
  final DuesRepository repository;

  GetDuesUseCase(this.repository);

  Future<Either<Failure, List<DueItem>>> call() async {
    return await repository.getDues();
  }
}
