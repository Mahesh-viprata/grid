import "package:flutter_bloc/flutter_bloc.dart";
import "package:equatable/equatable.dart";
import "../../domain/entities/due_item.dart";
import "../../domain/usecases/get_dues_usecase.dart";
import "../../domain/usecases/mark_due_paid_usecase.dart";
import "../../domain/usecases/format_whatsapp_reminder_usecase.dart";
import "../../domain/usecases/set_ptp_commitment_usecase.dart";
import "../../domain/usecases/record_due_payment_usecase.dart";
import "../../domain/usecases/create_custom_due_usecase.dart";

// Events
abstract class DuesEvent extends Equatable {
  const DuesEvent();

  @override
  List<Object?> get props => [];
}

class LoadDues extends DuesEvent {
  const LoadDues();
}

class MarkDueAsPaid extends DuesEvent {
  final String dueId;
  const MarkDueAsPaid(this.dueId);

  @override
  List<Object?> get props => [dueId];
}

class SetPtpCommitment extends DuesEvent {
  final String dueId;
  final String ptpDate;
  final String ptpNotes;

  const SetPtpCommitment({
    required this.dueId,
    required this.ptpDate,
    required this.ptpNotes,
  });

  @override
  List<Object?> get props => [dueId, ptpDate, ptpNotes];
}

class RecordDuePayment extends DuesEvent {
  final String dueId;
  final double amount;
  final String paymentMode;
  final String tenure;
  final double discount;
  final double lateFine;

  const RecordDuePayment({
    required this.dueId,
    required this.amount,
    required this.paymentMode,
    required this.tenure,
    this.discount = 0,
    this.lateFine = 0,
  });

  @override
  List<Object?> get props => [dueId, amount, paymentMode, tenure, discount, lateFine];
}

class CreateCustomDueEvent extends DuesEvent {
  final DueItem due;
  const CreateCustomDueEvent(this.due);

  @override
  List<Object?> get props => [due];
}

class FormatWhatsAppReminderIntent extends DuesEvent {
  final DueItem due;
  const FormatWhatsAppReminderIntent(this.due);

  @override
  List<Object?> get props => [due];
}

class ClearWhatsAppIntent extends DuesEvent {
  const ClearWhatsAppIntent();
}

// States
abstract class DuesState extends Equatable {
  const DuesState();

  @override
  List<Object?> get props => [];
}

class DuesInitial extends DuesState {
  const DuesInitial();
}

class DuesLoading extends DuesState {
  const DuesLoading();
}

class DuesLoaded extends DuesState {
  final List<DueItem> dues;
  final String? reminderMessage;

  const DuesLoaded({
    required this.dues,
    this.reminderMessage,
  });

  DuesLoaded copyWith({
    List<DueItem>? dues,
    String? reminderMessage,
    bool clearReminder = false,
  }) {
    return DuesLoaded(
      dues: dues ?? this.dues,
      reminderMessage: clearReminder ? null : (reminderMessage ?? this.reminderMessage),
    );
  }

  @override
  List<Object?> get props => [dues, reminderMessage];
}

class DuesError extends DuesState {
  final String message;
  const DuesError(this.message);

  @override
  List<Object?> get props => [message];
}

// BLoC
class DuesBloc extends Bloc<DuesEvent, DuesState> {
  final GetDuesUseCase getDues;
  final MarkDuePaidUseCase markDuePaid;
  final FormatWhatsAppReminderUseCase formatWhatsAppReminder;
  final SetPtpCommitmentUseCase? setPtpCommitment;
  final RecordDuePaymentUseCase? recordPayment;
  final CreateCustomDueUseCase? createCustomDue;

  DuesBloc({
    required this.getDues,
    required this.markDuePaid,
    required this.formatWhatsAppReminder,
    this.setPtpCommitment,
    this.recordPayment,
    this.createCustomDue,
  }) : super(const DuesInitial()) {
    on<LoadDues>(_onLoadDues);
    on<MarkDueAsPaid>(_onMarkDueAsPaid);
    on<SetPtpCommitment>(_onSetPtpCommitment);
    on<RecordDuePayment>(_onRecordDuePayment);
    on<CreateCustomDueEvent>(_onCreateCustomDue);
    on<FormatWhatsAppReminderIntent>(_onFormatWhatsAppReminderIntent);
    on<ClearWhatsAppIntent>(_onClearWhatsAppIntent);
  }

  Future<void> _onLoadDues(
    LoadDues event,
    Emitter<DuesState> emit,
  ) async {
    emit(const DuesLoading());
    final result = await getDues();
    result.fold(
      (failure) => emit(DuesError(failure.message)),
      (dues) => emit(DuesLoaded(dues: dues)),
    );
  }

  Future<void> _onMarkDueAsPaid(
    MarkDueAsPaid event,
    Emitter<DuesState> emit,
  ) async {
    final result = await markDuePaid(event.dueId);
    await result.fold(
      (failure) async => emit(DuesError(failure.message)),
      (_) async {
        final duesResult = await getDues();
        duesResult.fold(
          (failure) => emit(DuesError(failure.message)),
          (dues) => emit(DuesLoaded(dues: dues)),
        );
      },
    );
  }

  Future<void> _onSetPtpCommitment(
    SetPtpCommitment event,
    Emitter<DuesState> emit,
  ) async {
    if (setPtpCommitment != null) {
      final res = await setPtpCommitment!(
        dueId: event.dueId,
        ptpDate: event.ptpDate,
        ptpNotes: event.ptpNotes,
      );
      await res.fold(
        (failure) async => emit(DuesError(failure.message)),
        (_) async {
          final duesResult = await getDues();
          duesResult.fold(
            (failure) => emit(DuesError(failure.message)),
            (dues) => emit(DuesLoaded(dues: dues)),
          );
        },
      );
    }
  }

  Future<void> _onRecordDuePayment(
    RecordDuePayment event,
    Emitter<DuesState> emit,
  ) async {
    if (recordPayment != null) {
      final res = await recordPayment!(
        dueId: event.dueId,
        amount: event.amount,
        paymentMode: event.paymentMode,
        tenure: event.tenure,
        discount: event.discount,
        lateFine: event.lateFine,
      );
      await res.fold(
        (failure) async => emit(DuesError(failure.message)),
        (_) async {
          final duesResult = await getDues();
          duesResult.fold(
            (failure) => emit(DuesError(failure.message)),
            (dues) => emit(DuesLoaded(dues: dues)),
          );
        },
      );
    }
  }

  Future<void> _onCreateCustomDue(
    CreateCustomDueEvent event,
    Emitter<DuesState> emit,
  ) async {
    if (createCustomDue != null) {
      final res = await createCustomDue!(event.due);
      await res.fold(
        (failure) async => emit(DuesError(failure.message)),
        (_) async {
          final duesResult = await getDues();
          duesResult.fold(
            (failure) => emit(DuesError(failure.message)),
            (dues) => emit(DuesLoaded(dues: dues)),
          );
        },
      );
    }
  }

  Future<void> _onFormatWhatsAppReminderIntent(
    FormatWhatsAppReminderIntent event,
    Emitter<DuesState> emit,
  ) async {
    if (state is DuesLoaded) {
      final current = state as DuesLoaded;
      final result = await formatWhatsAppReminder(event.due);
      result.fold(
        (failure) => emit(DuesError(failure.message)),
        (message) => emit(current.copyWith(reminderMessage: message)),
      );
    }
  }

  void _onClearWhatsAppIntent(
    ClearWhatsAppIntent event,
    Emitter<DuesState> emit,
  ) {
    if (state is DuesLoaded) {
      final current = state as DuesLoaded;
      emit(current.copyWith(clearReminder: true));
    }
  }
}
