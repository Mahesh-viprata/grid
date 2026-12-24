import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/database_service.dart';
import '../../../../core/services/notification_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';
import '../../../../core/widgets/hg_brand_logo.dart';
import '../../../../core/widgets/hg_hero_card.dart';
import '../../../../core/widgets/hg_surface_card.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  static const String authorizedEmail = 'admin@hostelgrid.com';
  static const String authorizedPassword = 'HostelGridDemo@2026';

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  bool _obscurePassword = true;
  bool _agreeToTerms = false;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController();
    _passwordController = TextEditingController();
    _emailController.addListener(_onFieldChanged);
    _passwordController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    setState(() {});
  }

  bool get _isLoginEnabled =>
      _agreeToTerms &&
      _emailController.text.trim().isNotEmpty &&
      _passwordController.text.isNotEmpty;

  @override
  void dispose() {
    _emailController.removeListener(_onFieldChanged);
    _passwordController.removeListener(_onFieldChanged);
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final hg = context.hg;
    if (!_agreeToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Please accept the Terms & Conditions and Privacy Policy to continue',
          ),
          backgroundColor: hg.danger,
          duration: const Duration(seconds: 3),
        ),
      );
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.toLowerCase() != LoginPage.authorizedEmail ||
        password != LoginPage.authorizedPassword) {
      HapticFeedback.heavyImpact();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Invalid email or password. Please try again.'),
          backgroundColor: hg.danger,
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    AppRouter.isPinUnlockedThisSession = true;

    bool isSetupCompleted = false;
    if (sl.isRegistered<SharedPrefsService>()) {
      final sharedPrefs = sl<SharedPrefsService>();
      await sharedPrefs.setBool('is_logged_in', true);
      isSetupCompleted = sharedPrefs.getBool('is_setup_completed') ?? false;

      if (sl.isRegistered<NotificationService>()) {
        try {
          final notif = sl<NotificationService>();
          await notif.requestPermissions();
          if (sl.isRegistered<DatabaseService>()) {
            await notif.syncPendingDatabaseReminders(sl<DatabaseService>());
          }
        } catch (_) {}
      }
    }

    if (mounted) {
      final target = isSetupCompleted ? '/' : '/setup';
      try {
        context.go(target);
      } catch (_) {
        Navigator.of(context).pushReplacementNamed(target);
      }
    }
  }

  void _navigateToTerms() {
    try {
      context.push('/terms');
    } catch (_) {
      Navigator.of(context).pushNamed('/terms');
    }
  }

  void _navigateToPrivacy() {
    try {
      context.push('/privacy');
    } catch (_) {
      Navigator.of(context).pushNamed('/privacy');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;

    return Scaffold(
      backgroundColor: hg.canvas,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Signature Emerald Obsidian Brand Header Card
                  HgHeroCard(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                    borderRadius: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const HgBrandLogo(
                          markSize: 32,
                          wordmarkSize: 21,
                          onHero: true,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Sign in to manage your hostel',
                          style: AppTheme.display(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            height: 1.15,
                            color: hg.heroInk,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'PG & Hostel Operations Platform — all operational records remain on this device.',
                          style: TextStyle(
                            fontSize: 12.5,
                            height: 1.38,
                            color: hg.heroInkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Elevated Auth Card
                  HgSurfaceCard(
                    padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                    borderRadius: 22,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Email Address',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: hg.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('email_field'),
                          controller: _emailController,
                          style: TextStyle(color: hg.ink, fontSize: 15),
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: InputDecoration(
                            hintText: 'Enter admin email',
                            prefixIcon: Icon(
                              Icons.mail_outline_rounded,
                              size: 20,
                              color: hg.inkMuted,
                            ),
                            fillColor: hg.surfaceTonal,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Password',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: hg.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          key: const Key('password_field'),
                          controller: _passwordController,
                          style: TextStyle(color: hg.ink, fontSize: 15),
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) {
                            if (_isLoginEnabled) _handleLogin();
                          },
                          decoration: InputDecoration(
                            hintText: 'Enter password',
                            prefixIcon: Icon(
                              HgIcons.lock,
                              size: 20,
                              color: hg.inkMuted,
                            ),
                            suffixIcon: IconButton(
                              key: const Key('password_visibility_toggle'),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                                size: 20,
                                color: hg.inkMuted,
                              ),
                              onPressed: () {
                                setState(() => _obscurePassword = !_obscurePassword);
                              },
                            ),
                            fillColor: hg.surfaceTonal,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              height: 24,
                              width: 24,
                              child: Checkbox(
                                key: const Key('terms_checkbox'),
                                value: _agreeToTerms,
                                onChanged: (val) {
                                  HapticFeedback.selectionClick();
                                  setState(() => _agreeToTerms = val ?? false);
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 1),
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () =>
                                          setState(() => _agreeToTerms = !_agreeToTerms),
                                      child: Text(
                                        'I agree to the ',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: hg.inkSecondary,
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      key: const Key('terms_link'),
                                      onTap: _navigateToTerms,
                                      child: Text(
                                        'Terms & Conditions',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: hg.brand,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.underline,
                                          decorationColor: hg.brand,
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: () =>
                                          setState(() => _agreeToTerms = !_agreeToTerms),
                                      child: Text(
                                        ' and ',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: hg.inkSecondary,
                                        ),
                                      ),
                                    ),
                                    GestureDetector(
                                      key: const Key('privacy_link'),
                                      onTap: _navigateToPrivacy,
                                      child: Text(
                                        'Privacy Policy',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: hg.brand,
                                          fontWeight: FontWeight.w700,
                                          decoration: TextDecoration.underline,
                                          decorationColor: hg.brand,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        SizedBox(
                          height: 52,
                          child: ElevatedButton(
                            key: const Key('login_button'),
                            onPressed: _isLoginEnabled ? _handleLogin : null,
                            child: const Text('Login'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
