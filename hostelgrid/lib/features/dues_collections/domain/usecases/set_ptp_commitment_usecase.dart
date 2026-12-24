import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../repositories/dues_repository.dart';

class SetPtpCommitmentUseCase {
  final DuesRepository repository;
  SetPtpCommitmentUseCase(this.repository);

  Future<Either<Failure, void>> call({
    required String dueId,
    required String ptpDate,
    required String ptpNotes,
  }) async {
    return await repository.setPtpCommitment(
      dueId: dueId,
      ptpDate: ptpDate,
      ptpNotes: ptpNotes,
    );
  }
}
