import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../domain/entities/dashboard_metrics.dart';
import '../../domain/usecases/get_dashboard_metrics_usecase.dart';

// Events
abstract class DashboardEvent extends Equatable {
  const DashboardEvent();

  @override
  List<Object?> get props => [];
}

class LoadDashboardMetrics extends DashboardEvent {
  const LoadDashboardMetrics();
}

// States
abstract class DashboardState extends Equatable {
  const DashboardState();

  @override
  List<Object?> get props => [];
}

class DashboardInitial extends DashboardState {
  const DashboardInitial();
}

class DashboardLoading extends DashboardState {
  const DashboardLoading();
}

class DashboardLoaded extends DashboardState {
  final DashboardMetrics metrics;

  const DashboardLoaded(this.metrics);

  @override
  List<Object?> get props => [metrics];
}

class DashboardError extends DashboardState {
  final String message;

  const DashboardError(this.message);

  @override
  List<Object?> get props => [message];
}

// BLoC
class DashboardBloc extends Bloc<DashboardEvent, DashboardState> {
  final GetDashboardMetricsUseCase getDashboardMetrics;

  DashboardBloc(this.getDashboardMetrics) : super(const DashboardInitial()) {
    on<LoadDashboardMetrics>(_onLoadMetrics);
  }

  Future<void> _onLoadMetrics(
    LoadDashboardMetrics event,
    Emitter<DashboardState> emit,
  ) async {
    emit(const DashboardLoading());
    final result = await getDashboardMetrics();
    result.fold(
      (failure) => emit(DashboardError(failure.message)),
      (metrics) => emit(DashboardLoaded(metrics)),
    );
  }
}
