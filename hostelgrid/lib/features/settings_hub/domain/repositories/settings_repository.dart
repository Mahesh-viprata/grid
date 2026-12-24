import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../entities/property.dart';

abstract class SettingsRepository {
  Future<Either<Failure, Property>> getProperty();
  Future<Either<Failure, void>> saveProperty(Property property);
}
