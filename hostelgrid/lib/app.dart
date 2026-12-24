import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'core/di/injection_container.dart';
import 'core/services/shared_prefs_service.dart';
import 'features/dashboard/presentation/bloc/dashboard_bloc.dart';
import 'features/bed_matrix/presentation/bloc/bed_matrix_bloc.dart';
import 'features/dues_collections/presentation/bloc/dues_bloc.dart';
import 'features/settings_hub/presentation/bloc/settings_bloc.dart';

class HostelGridApp extends StatefulWidget {
  final String? initialLocation;

  const HostelGridApp({super.key, this.initialLocation});

  @override
  State<HostelGridApp> createState() => _HostelGridAppState();
}

class _HostelGridAppState extends State<HostelGridApp> with WidgetsBindingObserver {
  GoRouter? _customRouter;
  DateTime? _backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialLocation != null) {
      _customRouter = AppRouter.createRouter(initialLocation: widget.initialLocation!);
    }
    // Load Settings lazily only when app is already configured, avoiding a
    // 4-BLoC cold-start SQLite stampede before splash/login finishes.
    if (sl.isRegistered<SharedPrefsService>()) {
      final prefs = sl<SharedPrefsService>();
      final ready = (prefs.getBool('is_logged_in') ?? false) &&
          (prefs.getBool('is_setup_completed') ?? false);
      if (ready && sl.isRegistered<DuesBloc>()) {
        sl<DuesBloc>().add(const LoadDues());
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _customRouter?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final paused = _backgroundedAt;
      _backgroundedAt = null;
      // Re-lock with App PIN if user left the app for >= 30 seconds.
      if (paused != null &&
          DateTime.now().difference(paused) >= const Duration(seconds: 30) &&
          sl.isRegistered<SharedPrefsService>()) {
        final prefs = sl<SharedPrefsService>();
        final hasPin = prefs.getBool('has_app_pin') ?? false;
        final loggedIn = prefs.getBool('is_logged_in') ?? false;
        final setupDone = prefs.getBool('is_setup_completed') ?? false;
        if (hasPin && loggedIn && setupDone) {
          AppRouter.isPinUnlockedThisSession = false;
          (_customRouter ?? AppRouter.router).go('/pin-verify');
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = _customRouter ?? AppRouter.router;

    return MultiBlocProvider(
      providers: [
        BlocProvider<DashboardBloc>.value(value: sl<DashboardBloc>()),
        BlocProvider<BedMatrixBloc>.value(value: sl<BedMatrixBloc>()),
        BlocProvider<DuesBloc>.value(value: sl<DuesBloc>()),
        BlocProvider<SettingsBloc>.value(value: sl<SettingsBloc>()),
      ],
      child: ValueListenableBuilder<ThemeMode>(
        valueListenable: AppTheme.themeModeNotifier,
        builder: (context, themeMode, _) {
          return MaterialApp.router(
            title: 'HostelGrid',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            routerConfig: router,
          );
        },
      ),
    );
  }
}
