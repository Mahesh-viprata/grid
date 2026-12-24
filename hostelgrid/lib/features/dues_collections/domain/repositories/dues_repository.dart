import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/utils/rent_cycle.dart';
import '../entities/due_item.dart';

abstract class DuesRepository {
  Future<Either<Failure, List<DueItem>>> getDues();
  Future<Either<Failure, void>> markDuePaid(String dueId);
  Future<Either<Failure, String>> formatWhatsAppReminder(DueItem due);
  Future<Either<Failure, void>> setPtpCommitment({
    required String dueId,
    required String ptpDate,
    required String ptpNotes,
  });
  Future<Either<Failure, void>> recordPayment({
    required String dueId,
    required double amount,
    required String paymentMode,
    String? paidDate,
    String tenure = RentCycle.tenureMonth,
    double discount = 0,
    double lateFine = 0,
  });
  Future<Either<Failure, void>> createCustomDue(DueItem due);
}
