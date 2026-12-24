import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dio/dio.dart';

import '../services/database_service.dart';
import '../services/shared_prefs_service.dart';
import '../services/secure_storage_service.dart';
import '../services/whatsapp_service.dart';
import '../services/notification_service.dart';
import '../services/location_service.dart';

// Dashboard
import '../../features/dashboard/domain/repositories/dashboard_repository.dart';
import '../../features/dashboard/data/repositories/dashboard_repository_impl.dart';
import '../../features/dashboard/domain/usecases/get_dashboard_metrics_usecase.dart';
import '../../features/dashboard/presentation/bloc/dashboard_bloc.dart';

// Bed Matrix
import '../../features/bed_matrix/domain/repositories/room_bed_repository.dart';
import '../../features/bed_matrix/data/repositories/room_bed_repository_impl.dart';
import '../../features/bed_matrix/domain/usecases/get_rooms_with_beds_usecase.dart';
import '../../features/bed_matrix/domain/usecases/update_bed_status_usecase.dart';
import '../../features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';

// Dues
import '../../features/dues_collections/domain/repositories/dues_repository.dart';
import '../../features/dues_collections/data/repositories/dues_repository_impl.dart';
import '../../features/dues_collections/domain/usecases/get_dues_usecase.dart';
import '../../features/dues_collections/domain/usecases/mark_due_paid_usecase.dart';
import '../../features/dues_collections/domain/usecases/format_whatsapp_reminder_usecase.dart';
import '../../features/dues_collections/domain/usecases/set_ptp_commitment_usecase.dart';
import '../../features/dues_collections/domain/usecases/record_due_payment_usecase.dart';
import '../../features/dues_collections/domain/usecases/create_custom_due_usecase.dart';

import '../../features/dues_collections/presentation/bloc/dues_bloc.dart';

// Settings
import '../../features/settings_hub/domain/repositories/settings_repository.dart';
import '../../features/settings_hub/data/repositories/settings_repository_impl.dart';
import '../../features/settings_hub/domain/usecases/get_property_usecase.dart';
import '../../features/settings_hub/domain/usecases/save_property_usecase.dart';
import '../../features/settings_hub/presentation/bloc/settings_bloc.dart';

final sl = GetIt.instance;

Future<void> initDependencies() async {
  // Services & Storage
  if (!sl.isRegistered<SharedPreferences>()) {
    final sharedPreferences = await SharedPreferences.getInstance();
    sl.registerLazySingleton<SharedPreferences>(() => sharedPreferences);
  }
  if (!sl.isRegistered<SharedPrefsService>()) {
    sl.registerLazySingleton<SharedPrefsService>(() => SharedPrefsService(sl()));
  }
  if (!sl.isRegistered<SecureStorageService>()) {
    sl.registerLazySingleton<SecureStorageService>(() => SecureStorageService());
  }
  if (!sl.isRegistered<DatabaseService>()) {
    sl.registerLazySingleton<DatabaseService>(() => DatabaseService());
  }
  if (!sl.isRegistered<WhatsAppService>()) {
    sl.registerLazySingleton<WhatsAppService>(() => WhatsAppService(sl()));
  }
  if (!sl.isRegistered<NotificationService>()) {
    sl.registerLazySingleton<NotificationService>(() => NotificationService());
  }

  // Networking
  if (!sl.isRegistered<Dio>()) {
    sl.registerLazySingleton<Dio>(() => Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    )));
  }

  if (!sl.isRegistered<LocationService>()) {
    sl.registerLazySingleton<LocationService>(() => LocationService(dio: sl()));
  }

  // Repositories
  if (!sl.isRegistered<DashboardRepository>()) {
    sl.registerLazySingleton<DashboardRepository>(() => DashboardRepositoryImpl(sl()));
  }
  if (!sl.isRegistered<RoomBedRepository>()) {
    sl.registerLazySingleton<RoomBedRepository>(() => RoomBedRepositoryImpl(sl()));
  }
  if (!sl.isRegistered<DuesRepository>()) {
    sl.registerLazySingleton<DuesRepository>(() => DuesRepositoryImpl(sl()));
  }
  if (!sl.isRegistered<SettingsRepository>()) {
    sl.registerLazySingleton<SettingsRepository>(() => SettingsRepositoryImpl(sl()));
  }

  // UseCases
  if (!sl.isRegistered<GetDashboardMetricsUseCase>()) {
    sl.registerLazySingleton<GetDashboardMetricsUseCase>(() => GetDashboardMetricsUseCase(sl()));
  }
  if (!sl.isRegistered<GetRoomsWithBedsUseCase>()) {
    sl.registerLazySingleton<GetRoomsWithBedsUseCase>(() => GetRoomsWithBedsUseCase(sl()));
  }
  if (!sl.isRegistered<UpdateBedStatusUseCase>()) {
    sl.registerLazySingleton<UpdateBedStatusUseCase>(() => UpdateBedStatusUseCase(sl()));
  }
  if (!sl.isRegistered<GetDuesUseCase>()) {
    sl.registerLazySingleton<GetDuesUseCase>(() => GetDuesUseCase(sl()));
  }
  if (!sl.isRegistered<MarkDuePaidUseCase>()) {
    sl.registerLazySingleton<MarkDuePaidUseCase>(() => MarkDuePaidUseCase(sl()));
  }
  if (!sl.isRegistered<FormatWhatsAppReminderUseCase>()) {
    sl.registerLazySingleton<FormatWhatsAppReminderUseCase>(() => FormatWhatsAppReminderUseCase(sl()));
  }
  if (!sl.isRegistered<SetPtpCommitmentUseCase>()) {
    sl.registerLazySingleton<SetPtpCommitmentUseCase>(() => SetPtpCommitmentUseCase(sl()));
  }
  if (!sl.isRegistered<RecordDuePaymentUseCase>()) {
    sl.registerLazySingleton<RecordDuePaymentUseCase>(() => RecordDuePaymentUseCase(sl()));
  }
  if (!sl.isRegistered<CreateCustomDueUseCase>()) {
    sl.registerLazySingleton<CreateCustomDueUseCase>(() => CreateCustomDueUseCase(sl()));
  }

  if (!sl.isRegistered<GetPropertyUseCase>()) {
    sl.registerLazySingleton<GetPropertyUseCase>(() => GetPropertyUseCase(sl()));
  }
  if (!sl.isRegistered<SavePropertyUseCase>()) {
    sl.registerLazySingleton<SavePropertyUseCase>(() => SavePropertyUseCase(sl()));
  }

  // BLoCs
  if (!sl.isRegistered<DashboardBloc>()) {
    sl.registerLazySingleton<DashboardBloc>(() => DashboardBloc(sl()));
  }
  if (!sl.isRegistered<BedMatrixBloc>()) {
    sl.registerLazySingleton<BedMatrixBloc>(() => BedMatrixBloc(
      getRoomsWithBeds: sl(),
      updateBedStatus: sl(),
    ));
  }
  if (!sl.isRegistered<DuesBloc>()) {
    sl.registerLazySingleton<DuesBloc>(() => DuesBloc(
      getDues: sl(),
      markDuePaid: sl(),
      formatWhatsAppReminder: sl(),
      setPtpCommitment: sl(),
      recordPayment: sl(),
      createCustomDue: sl(),
    ));
  }
  if (!sl.isRegistered<SettingsBloc>()) {
    sl.registerLazySingleton<SettingsBloc>(() => SettingsBloc(
      getProperty: sl(),
      saveProperty: sl(),
    ));
  }
}
