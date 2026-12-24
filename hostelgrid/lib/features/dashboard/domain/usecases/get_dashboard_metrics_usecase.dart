import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/dashboard_metrics.dart';
import '../repositories/dashboard_repository.dart';

class GetDashboardMetricsUseCase {
  final DashboardRepository repository;

  GetDashboardMetricsUseCase(this.repository);

  Future<Either<Failure, DashboardMetrics>> call() async {
    return await repository.getMetrics();
  }
}
