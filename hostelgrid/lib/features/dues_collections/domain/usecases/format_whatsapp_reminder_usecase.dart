import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/due_item.dart';
import '../repositories/dues_repository.dart';

class FormatWhatsAppReminderUseCase {
  final DuesRepository repository;

  FormatWhatsAppReminderUseCase(this.repository);

  Future<Either<Failure, String>> call(DueItem due) async {
    return await repository.formatWhatsAppReminder(due);
  }
}
