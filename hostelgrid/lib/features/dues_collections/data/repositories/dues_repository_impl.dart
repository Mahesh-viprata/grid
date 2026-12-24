import "package:dartz/dartz.dart";
import "../../../../core/di/injection_container.dart";
import "../../../../core/errors/failures.dart";
import "../../../../core/services/database_service.dart";
import "../../../../core/services/whatsapp_service.dart";
import "../../../../core/utils/app_date.dart";
import "../../../../core/utils/rent_cycle.dart";
import "../../../../core/utils/whatsapp_template_engine.dart";
import "../models/due_item_model.dart";
import "../../domain/entities/due_item.dart";
import "../../domain/repositories/dues_repository.dart";

class DuesRepositoryImpl implements DuesRepository {
  final DatabaseService databaseService;
  DuesRepositoryImpl(this.databaseService);

  @override
  Future<Either<Failure, List<DueItem>>> getDues() async {
    try {
      try {
        await databaseService.generateNextCycleDues();
      } catch (_) {
        // Cycle generation must never block reading existing dues.
      }
      final duesRows = await databaseService.getDues();
      final residentRows = await databaseService.getResidents();

      final Map<String, String> residentPhones = {
        for (final res in residentRows)
          res["id"] as String: res["phone"] as String,
      };

      final dues = duesRows.map((d) {
        final resId = d["resident_id"] as String;
        final phone = residentPhones[resId];
        return DueItemModel.fromMap(d, phone);
      }).toList();

      return Right(dues);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> markDuePaid(String dueId) async {
    try {
      await databaseService.markDuePaid(dueId);
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, String>> formatWhatsAppReminder(DueItem due) async {
    try {
      final properties = await databaseService.getProperties();
      final propName = properties.isNotEmpty
          ? (properties.first["name"] as String? ?? "HostelGrid")
          : "HostelGrid";
      final rawUpi = properties.isNotEmpty ? (properties.first["upi_id"] as String?) : null;
      final upiId = (rawUpi != null && rawUpi.trim().isNotEmpty) ? rawUpi.trim() : '';

      final formattedAmount = due.amount.toStringAsFixed(0);
      final waService = sl.isRegistered<WhatsAppService>() ? sl<WhatsAppService>() : null;
      final template = waService?.dueTemplate ?? WhatsAppTemplateEngine.defaultDueReminder;
      final message = WhatsAppTemplateEngine.substitute(template, {
        'tenant_name': due.residentName,
        'resident_name': due.residentName,
        'amount': formattedAmount,
        'room_number': due.roomNumber,
        'bed_label': due.bedLabel,
        'due_date': AppDate.display(due.dueDate),
        'hostel_name': propName,
        'upi_id': upiId,
      });
      return Right(message);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> setPtpCommitment({
    required String dueId,
    required String ptpDate,
    required String ptpNotes,
  }) async {
    try {
      await databaseService.setPtpCommitment(
        dueId: dueId,
        ptpDate: ptpDate,
        ptpNotes: ptpNotes,
      );
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> recordPayment({
    required String dueId,
    required double amount,
    required String paymentMode,
    String? paidDate,
    String tenure = RentCycle.tenureMonth,
    double discount = 0,
    double lateFine = 0,
  }) async {
    try {
      await databaseService.recordPayment(
        dueId: dueId,
        amount: amount,
        paymentMode: paymentMode,
        paidDate: paidDate,
        tenure: tenure,
        discount: discount,
        lateFine: lateFine,
      );
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> createCustomDue(DueItem due) async {
    try {
      final model = DueItemModel.fromEntity(due);
      await databaseService.createCustomDue(model.toMap());
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
