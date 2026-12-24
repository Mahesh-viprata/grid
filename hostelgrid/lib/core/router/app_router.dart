import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../di/injection_container.dart';
import '../services/shared_prefs_service.dart';
import 'scaffold_with_nav_bar.dart';
import '../../features/dashboard/presentation/pages/dashboard_page.dart';
import '../../features/setup_wizard/presentation/pages/setup_wizard_page.dart';
import '../../features/bed_matrix/presentation/pages/bed_matrix_page.dart';
import '../../features/dues_collections/presentation/pages/dues_page.dart';
import '../../features/settings_hub/presentation/pages/settings_page.dart';
import '../../features/residents/presentation/pages/resident_directory_page.dart';
import '../../features/admission/presentation/pages/walkin_admission_page.dart';
import '../../features/vacating/presentation/pages/vacating_pipeline_page.dart';
import '../../features/revenue/presentation/pages/monthly_revenue_page.dart';
import '../../features/building_twin/presentation/pages/building_twin_page.dart';
import '../../features/bed_matrix/presentation/pages/room_management_page.dart';
import '../../features/onboarding/presentation/pages/onboarding_welcome_page.dart';
import '../../features/incidents/presentation/pages/incidents_diary_page.dart';
import '../../features/splash/presentation/pages/splash_screen.dart';
import '../../features/settings_hub/presentation/pages/hostel_profile_detail_page.dart';
import '../../features/settings_hub/presentation/pages/due_automation_detail_page.dart';
import '../../features/settings_hub/presentation/pages/hostel_rules_detail_page.dart';
import '../../features/settings_hub/presentation/pages/whatsapp_templates_detail_page.dart';
import '../../features/availability/presentation/pages/bed_availability_page.dart';
import '../../features/auth/presentation/pages/login_page.dart';
import '../../features/auth/presentation/pages/app_pin_page.dart';
import '../../features/legal/presentation/pages/terms_and_conditions_page.dart';
import '../../features/legal/presentation/pages/privacy_policy_page.dart';
import '../../features/onboarding/presentation/pages/walkthrough_page.dart';

import '../widgets/hg_empty_state.dart';

class AppRouter {
  static final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
  static String initialLocation = '/splash';
  static GoRouter? _cachedRouter;

  /// Session flag tracking whether the 4-digit App Security PIN has been unlocked
  /// in the current foreground session. Reset on logout, wipe, or background timeout.
  static bool isPinUnlockedThisSession = false;

  static GoRouter get router => _cachedRouter ??= createRouter(initialLocation: initialLocation);

  /// Deep-links to the targeted screen based on local push notification payload (HG-06).
  static void handleNotificationPayload(String? payload) {
    if (payload == null || payload.trim().isEmpty) return;
    try {
      if (sl.isRegistered<SharedPrefsService>()) {
        final prefs = sl<SharedPrefsService>();
        final hasPin = prefs.getBool('has_app_pin') ?? false;
        if (hasPin && !isPinUnlockedThisSession) {
          router.go('/pin-verify');
          return;
        }
      }
      if (payload.startsWith('due:')) {
        final dueId = payload.substring(4).trim();
        router.go('/dues?dueId=$dueId');
      } else if (payload.startsWith('user_log:')) {
        final logId = payload.substring(9).trim();
        router.go('/incidents?logId=$logId');
      }
    } catch (_) {
      // Defensive: malformed payload must never crash router
    }
  }

  static GoRouter createRouter({String initialLocation = '/splash'}) {
    return GoRouter(
      navigatorKey: _rootNavigatorKey,
      initialLocation: initialLocation,
      errorBuilder: (context, state) => Scaffold(
        body: HgEmptyState(
          icon: Icons.explore_off_outlined,
          title: 'Screen not found',
          message: 'This link is unavailable. Return to the HostelGrid dashboard.',
          actionLabel: 'Go to Dashboard',
          onAction: () => context.go('/'),
        ),
      ),
      redirect: (context, state) {
        if (!sl.isRegistered<SharedPrefsService>()) return null;
        if (state.matchedLocation == '/splash') return null;

        final sharedPrefs = sl<SharedPrefsService>();
        final isLoggedIn = sharedPrefs.getBool('is_logged_in') ?? false;
        final hasSeenWalkthrough = sharedPrefs.getBool('has_seen_walkthrough') ?? false;
        final currentLoc = state.matchedLocation;

        if (!isLoggedIn &&
            currentLoc != '/login' &&
            currentLoc != '/terms' &&
            currentLoc != '/privacy' &&
            currentLoc != '/splash' &&
            currentLoc != '/walkthrough') {
          return hasSeenWalkthrough ? '/login' : '/walkthrough';
        }

        final isSetupCompleted = sharedPrefs.getBool('is_setup_completed') ?? false;
        final isGoingToSetup = currentLoc == '/setup';

        if (!isSetupCompleted &&
            !isGoingToSetup &&
            currentLoc != '/login' &&
            currentLoc != '/terms' &&
            currentLoc != '/privacy' &&
            currentLoc != '/walkthrough') {
          return '/setup';
        }

        final hasAppPin = sharedPrefs.getBool('has_app_pin') ?? false;
        if (isLoggedIn &&
            isSetupCompleted &&
            hasAppPin &&
            !isPinUnlockedThisSession &&
            currentLoc != '/pin-verify' &&
            currentLoc != '/pin-setup' &&
            currentLoc != '/login' &&
            currentLoc != '/terms' &&
            currentLoc != '/privacy') {
          return '/pin-verify';
        }
        return null;
      },
      routes: [
        // Walkthrough Route (Post-Splash Feature Introduction)
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/walkthrough',
          builder: (context, state) => const WalkthroughPage(),
        ),

        // Auth and Legal Routes
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/login',
          builder: (context, state) => const LoginPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/pin-setup',
          builder: (context, state) => const AppPinPage(mode: PinPageMode.setup),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/pin-verify',
          builder: (context, state) => const AppPinPage(mode: PinPageMode.verify),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/pin-manage',
          builder: (context, state) => const AppPinPage(mode: PinPageMode.manage),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/terms',
          builder: (context, state) => const TermsAndConditionsPage(),
        ),
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/privacy',
          builder: (context, state) => const PrivacyPolicyPage(),
        ),

        // Splash Screen Route (App Opening Screen)
        GoRoute(
          parentNavigatorKey: _rootNavigatorKey,
          path: '/splash',
          builder: (context, state) => const SplashScreen(),
        ),

      // Standalone Setup Wizard Route (Full screen, no bottom bar)
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/setup',
        builder: (context, state) => const SetupWizardPage(),
      ),

      // New Screens for Dashboard & Property Management Operations
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/residents',
        builder: (context, state) => const ResidentDirectoryPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/admission',
        builder: (context, state) {
          final bedId = state.uri.queryParameters['bedId'];
          final residentId = state.uri.queryParameters['residentId'];
          final name = state.uri.queryParameters['name'];
          final phone = state.uri.queryParameters['phone'];
          final deposit = state.uri.queryParameters['deposit'];
          return WalkInAdmissionPage(
            initialBedId: bedId,
            residentId: residentId,
            prefillName: name,
            prefillPhone: phone,
            prefillDeposit: deposit,
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/vacating',
        builder: (context, state) => const VacatingPipelinePage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/revenue',
        builder: (context, state) => const MonthlyRevenuePage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/building-twin',
        builder: (context, state) => const BuildingTwinPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/availability',
        builder: (context, state) {
          final sharingStr = state.uri.queryParameters['sharing'];
          final floorStr = state.uri.queryParameters['floor'];
          final dateStr = state.uri.queryParameters['targetDate'];
          final sharing = sharingStr != null ? int.tryParse(sharingStr) : null;
          final floor = floorStr != null ? int.tryParse(floorStr) : null;
          final targetDate = dateStr != null ? DateTime.tryParse(dateStr) : null;
          return BedAvailabilityPage(
            initialSharing: sharing,
            initialFloor: floor,
            initialTargetDate: targetDate,
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/manage-rooms',
        builder: (context, state) => const RoomManagementPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/welcome',
        builder: (context, state) => const OnboardingWelcomePage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/onboarding',
        builder: (context, state) => const OnboardingWelcomePage(),
      ),

      // Settings Detail Routes
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/profile',
        builder: (context, state) => const HostelProfileDetailPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/due-automation',
        builder: (context, state) => const DueAutomationDetailPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/rules',
        builder: (context, state) => const HostelRulesDetailPage(),
      ),
      GoRoute(
        parentNavigatorKey: _rootNavigatorKey,
        path: '/settings/templates',
        builder: (context, state) => const WhatsAppTemplatesDetailPage(),
      ),

      // Stateful Nested Navigation with persistent Serene Grid Bottom Navigation Bar
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return ScaffoldWithNavBar(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DashboardPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/matrix',
                builder: (context, state) => const BedMatrixPage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/dues',
                builder: (context, state) => DuesPage(initialDueId: state.uri.queryParameters['dueId']),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/incidents',
                builder: (context, state) => IncidentsDiaryPage(
                  initialLogId: state.uri.queryParameters['logId'],
                  initialTab: state.uri.queryParameters['tab'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  }
}
