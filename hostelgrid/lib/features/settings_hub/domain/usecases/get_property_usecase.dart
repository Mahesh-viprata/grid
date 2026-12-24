import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/property.dart';
import '../repositories/settings_repository.dart';

class GetPropertyUseCase {
  final SettingsRepository repository;

  GetPropertyUseCase(this.repository);

  Future<Either<Failure, Property>> call() async {
    return await repository.getProperty();
  }
}
