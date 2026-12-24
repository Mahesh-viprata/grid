import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/hg_brand_logo.dart';

class SplashScreen extends StatefulWidget {
  final int splashDurationMs;

  const SplashScreen({
    super.key,
    this.splashDurationMs = 1100,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animationController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _textFadeAnimation;
  late final Animation<Offset> _textSlideAnimation;
  Timer? _navTimer;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 780),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 0.86, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
      ),
    );

    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOut),
      ),
    );

    _textFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.32, 1.0, curve: Curves.easeOut),
      ),
    );

    _textSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.32, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _animationController.forward();
    _scheduleNavigation();
  }

  void _scheduleNavigation() {
    final isTest = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    final duration = isTest ? widget.splashDurationMs.clamp(50, 300) : widget.splashDurationMs;

    _navTimer = Timer(Duration(milliseconds: duration), () {
      if (!mounted) return;
      _checkSetupAndNavigate();
    });
  }

  void _checkSetupAndNavigate() {
    if (!mounted) return;

    bool isSetupCompleted = false;
    bool isLoggedIn = false;
    bool hasSeenWalkthrough = false;
    bool hasAppPin = false;
    if (sl.isRegistered<SharedPrefsService>()) {
      final prefs = sl<SharedPrefsService>();
      isSetupCompleted = prefs.getBool('is_setup_completed') ?? false;
      isLoggedIn = prefs.getBool('is_logged_in') ?? false;
      hasSeenWalkthrough = prefs.getBool('has_seen_walkthrough') ?? false;
      hasAppPin = prefs.getBool('has_app_pin') ?? false;
    }

    try {
      if (!hasSeenWalkthrough) {
        context.go('/walkthrough');
      } else if (!isLoggedIn) {
        context.go('/login');
      } else if (!isSetupCompleted) {
        context.go('/setup');
      } else if (hasAppPin && !AppRouter.isPinUnlockedThisSession) {
        context.go('/pin-verify');
      } else {
        context.go('/');
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _navTimer?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final logo = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: hg.heroSurfaceGlass,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: hg.heroBorderGlass, width: 1.2),
            boxShadow: [
              BoxShadow(
                color: hg.heroAccent.withValues(alpha: 0.22),
                blurRadius: 36,
                spreadRadius: -4,
              ),
            ],
          ),
          child: const HgBrandLogo(
            markSize: 52,
            showWordmark: false,
            onHero: true,
          ),
        ),
        const SizedBox(height: 18),
        const HgBrandLogo(
          markSize: 0,
          wordmarkSize: 34,
          onHero: true,
        ),
      ],
    );

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [hg.heroStart, hg.heroEnd],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _SplashMeshPainter(accent: hg.heroAccent),
              ),
            ),
            SafeArea(
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  children: [
                    const Spacer(flex: 3),
                    if (reduceMotion)
                      logo
                    else
                      FadeTransition(
                        opacity: _fadeAnimation,
                        child: ScaleTransition(
                          scale: _scaleAnimation,
                          child: logo,
                        ),
                      ),
                    const Spacer(flex: 3),
                    FadeTransition(
                      opacity: reduceMotion
                          ? const AlwaysStoppedAnimation(1.0)
                          : _textFadeAnimation,
                      child: SlideTransition(
                        position: reduceMotion
                            ? const AlwaysStoppedAnimation(Offset.zero)
                            : _textSlideAnimation,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 34, left: 24, right: 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'The Visual Bed & Room Management Platform',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: hg.heroInk,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: hg.heroSurfaceGlass,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: hg.heroBorderGlass),
                                ),
                                child: Text(
                                  'Made in India 🇮🇳',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: hg.heroInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashMeshPainter extends CustomPainter {
  final Color accent;
  const _SplashMeshPainter({required this.accent});

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          accent.withValues(alpha: 0.24),
          accent.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(size.width * 0.5, size.height * 0.42),
          radius: size.width * 0.68,
        ),
      );
    canvas.drawRect(Offset.zero & size, glow);

    final dot = Paint()..color = Colors.white.withValues(alpha: 0.05);
    for (double x = 18; x < size.width; x += 26) {
      for (double y = 18; y < size.height; y += 26) {
        canvas.drawCircle(Offset(x, y), 1.0, dot);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SplashMeshPainter oldDelegate) =>
      oldDelegate.accent != accent;
}
