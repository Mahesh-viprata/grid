import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/utils/rent_cycle.dart';
import '../repositories/dues_repository.dart';

class RecordDuePaymentUseCase {
  final DuesRepository repository;
  RecordDuePaymentUseCase(this.repository);

  Future<Either<Failure, void>> call({
    required String dueId,
    required double amount,
    required String paymentMode,
    String? paidDate,
    String tenure = RentCycle.tenureMonth,
    double discount = 0,
    double lateFine = 0,
  }) async {
    return await repository.recordPayment(
      dueId: dueId,
      amount: amount,
      paymentMode: paymentMode,
      paidDate: paidDate,
      tenure: tenure,
      discount: discount,
      lateFine: lateFine,
    );
  }
}
