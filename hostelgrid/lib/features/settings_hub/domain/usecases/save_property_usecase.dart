import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/property.dart';
import '../repositories/settings_repository.dart';

class SavePropertyUseCase {
  final SettingsRepository repository;

  SavePropertyUseCase(this.repository);

  Future<Either<Failure, void>> call(Property property) async {
    return await repository.saveProperty(property);
  }
}
