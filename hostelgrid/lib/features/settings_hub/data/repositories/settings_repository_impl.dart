import 'package:dartz/dartz.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/services/database_service.dart';
import '../models/property_model.dart';
import '../../domain/entities/property.dart';
import '../../domain/repositories/settings_repository.dart';

class SettingsRepositoryImpl implements SettingsRepository {
  final DatabaseService databaseService;

  SettingsRepositoryImpl(this.databaseService);

  @override
  Future<Either<Failure, Property>> getProperty() async {
    try {
      final properties = await databaseService.getProperties();
      if (properties.isNotEmpty) {
        return Right(PropertyModel.fromMap(properties.first));
      } else {
        const defaultProp = Property(
          id: 'prop_1',
          name: 'Sunrise Luxury PG',
          phone: '9876543210',
          upiId: '',
          reminderWindowDays: 4,
          graceDays: 3,
          dailyLateFine: 50.0,
        );
        await databaseService.saveProperty(PropertyModel.fromEntity(defaultProp));
        return const Right(defaultProp);
      }
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> saveProperty(Property property) async {
    try {
      final model = PropertyModel.fromEntity(property);
      await databaseService.saveProperty(model);
      return const Right(null);
    } catch (e) {
      return Left(DatabaseFailure(e.toString()));
    }
  }
}
