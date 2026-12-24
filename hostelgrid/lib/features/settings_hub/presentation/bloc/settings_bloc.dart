import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/property.dart';
import '../../domain/usecases/get_property_usecase.dart';
import '../../domain/usecases/save_property_usecase.dart';

// Events
abstract class SettingsEvent extends Equatable {
  const SettingsEvent();

  @override
  List<Object?> get props => [];
}

class LoadSettings extends SettingsEvent {
  const LoadSettings();
}

class UpdatePropertySettings extends SettingsEvent {
  final Property property;

  const UpdatePropertySettings(this.property);

  @override
  List<Object?> get props => [property];
}

// States
abstract class SettingsState extends Equatable {
  const SettingsState();

  @override
  List<Object?> get props => [];
}

class SettingsInitial extends SettingsState {
  const SettingsInitial();
}

class SettingsLoading extends SettingsState {
  const SettingsLoading();
}

class SettingsLoaded extends SettingsState {
  final Property property;
  final String? saveSuccessMessage;

  const SettingsLoaded(
    this.property, {
    this.saveSuccessMessage,
  });

  SettingsLoaded copyWith({
    Property? property,
    String? saveSuccessMessage,
    bool clearMessage = false,
  }) {
    return SettingsLoaded(
      property ?? this.property,
      saveSuccessMessage: clearMessage ? null : (saveSuccessMessage ?? this.saveSuccessMessage),
    );
  }

  @override
  List<Object?> get props => [property, saveSuccessMessage];
}

class SettingsError extends SettingsState {
  final String message;

  const SettingsError(this.message);

  @override
  List<Object?> get props => [message];
}

// BLoC
class SettingsBloc extends Bloc<SettingsEvent, SettingsState> {
  final GetPropertyUseCase getProperty;
  final SavePropertyUseCase saveProperty;

  SettingsBloc({
    required this.getProperty,
    required this.saveProperty,
  }) : super(const SettingsInitial()) {
    on<LoadSettings>(_onLoadSettings);
    on<UpdatePropertySettings>(_onUpdateSettings);
  }

  Future<void> _onLoadSettings(
    LoadSettings event,
    Emitter<SettingsState> emit,
  ) async {
    emit(const SettingsLoading());
    final result = await getProperty();
    result.fold(
      (failure) => emit(SettingsError(failure.message)),
      (property) => emit(SettingsLoaded(property)),
    );
  }

  Future<void> _onUpdateSettings(
    UpdatePropertySettings event,
    Emitter<SettingsState> emit,
  ) async {
    final result = await saveProperty(event.property);
    result.fold(
      (failure) => emit(SettingsError(failure.message)),
      (_) => emit(SettingsLoaded(
        event.property,
        saveSuccessMessage: 'Settings updated successfully',
      )),
    );
  }
}
