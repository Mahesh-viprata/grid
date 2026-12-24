import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/di/injection_container.dart';
import '../../../../core/router/app_router.dart';
import '../../../../core/services/secure_storage_service.dart';
import '../../../../core/services/shared_prefs_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/hg_icons.dart';

enum PinPageMode { setup, verify, manage }

class AppPinPage extends StatefulWidget {
  final PinPageMode mode;

  const AppPinPage({super.key, required this.mode});

  @override
  State<AppPinPage> createState() => _AppPinPageState();
}

class _AppPinPageState extends State<AppPinPage>
    with SingleTickerProviderStateMixin {
  String _enteredPin = '';
  String? _firstPinForConfirm;
  String? _errorMessage;
  bool _hasExistingPin = false;
  bool _isCurrentPinVerified = false;
  bool _isLoading = true;
  int _failedAttempts = 0;
  DateTime? _lockedUntil;
  Timer? _cooldownTimer;

  late final AnimationController _shakeController;
  late final Animation<double> _shakeOffset;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      duration: const Duration(milliseconds: 340),
      vsync: this,
    );
    _shakeOffset = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: -10.0), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -10.0, end: 10.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 10.0, end: -7.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -7.0, end: 5.0), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 5.0, end: 0.0), weight: 1),
    ]).animate(CurvedAnimation(parent: _shakeController, curve: Curves.easeOut));
    _loadPinState();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _loadPinState() async {
    try {
      final prefs = sl<SharedPrefsService>();
      final flag = prefs.getBool('has_app_pin') ?? false;
      final hasStored = await sl<SecureStorageService>().hasPin();
      if (mounted) {
        setState(() {
          _hasExistingPin = flag || hasStored;
          _isCurrentPinVerified = !_hasExistingPin;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isCurrentPinVerified = true;
          _isLoading = false;
        });
      }
    }
  }

  bool get _isLockedOut =>
      _lockedUntil != null && DateTime.now().isBefore(_lockedUntil!);

  int get _remainingLockSeconds {
    if (_lockedUntil == null) return 0;
    return _lockedUntil!.difference(DateTime.now()).inSeconds.clamp(0, 99);
  }

  void _triggerError(String message) {
    HapticFeedback.heavyImpact();
    _shakeController.forward(from: 0);
    setState(() {
      _enteredPin = '';
      _errorMessage = message;
    });
  }

  void _registerFailedVerify(String baseMessage) {
    _failedAttempts++;
    if (_failedAttempts >= 5) {
      _lockedUntil = DateTime.now().add(const Duration(seconds: 15));
      _failedAttempts = 0;
      _cooldownTimer?.cancel();
      _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        if (!_isLockedOut) {
          timer.cancel();
          setState(() => _errorMessage = null);
        } else {
          setState(() {});
        }
      });
      _triggerError('Too many wrong attempts. Wait ${_remainingLockSeconds}s.');
    } else {
      _triggerError(baseMessage);
    }
  }

  void _onDigitTap(String digit) {
    if (_isLockedOut || _enteredPin.length >= 4) return;
    HapticFeedback.selectionClick();
    setState(() {
      _errorMessage = null;
      _enteredPin += digit;
    });
    if (_enteredPin.length == 4) {
      _handleCompleteFourDigits();
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _errorMessage = null;
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
    });
  }

  Future<void> _handleCompleteFourDigits() async {
    if (widget.mode == PinPageMode.verify) {
      final isValid = await sl<SecureStorageService>().verifyPin(_enteredPin);
      if (!mounted) return;
      if (isValid) {
        HapticFeedback.mediumImpact();
        AppRouter.isPinUnlockedThisSession = true;
        context.go('/');
      } else {
        _registerFailedVerify('Incorrect PIN. Please try again.');
      }
      return;
    }

    // Manage mode with existing PIN: verify current PIN before allowing change/removal (SEC-02).
    if (widget.mode == PinPageMode.manage &&
        _hasExistingPin &&
        !_isCurrentPinVerified) {
      final isValid = await sl<SecureStorageService>().verifyPin(_enteredPin);
      if (!mounted) return;
      if (isValid) {
        HapticFeedback.mediumImpact();
        setState(() {
          _isCurrentPinVerified = true;
          _enteredPin = '';
          _errorMessage = null;
          _failedAttempts = 0;
        });
      } else {
        _registerFailedVerify('Current PIN is incorrect.');
      }
      return;
    }

    // Setup or Verified Manage mode: 2-step enter + confirm
    if (_firstPinForConfirm == null) {
      setState(() {
        _firstPinForConfirm = _enteredPin;
        _enteredPin = '';
        _errorMessage = null;
      });
    } else {
      if (_enteredPin == _firstPinForConfirm) {
        await _saveConfirmedPin(_enteredPin);
      } else {
        _firstPinForConfirm = null;
        _triggerError('PINs did not match. Enter a new 4-digit PIN.');
      }
    }
  }

  Future<void> _saveConfirmedPin(String pin) async {
    final hg = context.hg;
    await sl<SecureStorageService>().savePin(pin);
    await sl<SharedPrefsService>().setBool('has_app_pin', true);
    AppRouter.isPinUnlockedThisSession = true;
    if (!mounted) return;
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('4-Digit Security PIN configured'),
        backgroundColor: hg.success,
      ),
    );
    if (widget.mode == PinPageMode.setup) {
      context.go('/');
    } else {
      context.pop();
    }
  }

  Future<void> _skipPinSetup() async {
    await sl<SharedPrefsService>().setBool('has_app_pin', false);
    AppRouter.isPinUnlockedThisSession = true;
    if (!mounted) return;
    context.go('/');
  }

  Future<void> _removePin() async {
    await sl<SecureStorageService>().clearPin();
    await sl<SharedPrefsService>().setBool('has_app_pin', false);
    AppRouter.isPinUnlockedThisSession = true;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('App Security PIN removed')),
    );
    context.pop();
  }

  Future<void> _forgotPinRelogin() async {
    final prefs = sl<SharedPrefsService>();
    await prefs.setBool('is_logged_in', false);
    await prefs.setBool('has_app_pin', false);
    await sl<SecureStorageService>().clearPin();
    AppRouter.isPinUnlockedThisSession = false;
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final needsCurrentVerify = widget.mode == PinPageMode.manage &&
        _hasExistingPin &&
        !_isCurrentPinVerified;

    String title;
    String subtitle;
    if (widget.mode == PinPageMode.verify) {
      title = 'Enter App Security PIN';
      subtitle = 'Enter your 4-digit PIN to unlock HostelGrid';
    } else if (needsCurrentVerify) {
      title = 'Verify Current PIN';
      subtitle = 'Enter your existing 4-digit PIN before changing or disabling lock';
    } else if (_firstPinForConfirm != null) {
      title = 'Confirm 4-Digit PIN';
      subtitle = 'Re-enter the same 4-digit PIN to save';
    } else if (widget.mode == PinPageMode.setup) {
      title = 'Protect App with a PIN?';
      subtitle = 'Add an optional 4-digit lock on launch, or skip for now';
    } else {
      title = _hasExistingPin ? 'Set New App PIN' : 'Set App Security PIN';
      subtitle = 'Stored locally in encrypted device storage';
    }

    return Scaffold(
      backgroundColor: hg.canvas,
      appBar: widget.mode == PinPageMode.manage
          ? AppBar(
              backgroundColor: Colors.transparent,
              leading: IconButton(
                icon: Icon(Icons.arrow_back_rounded, color: hg.ink),
                onPressed: () => context.pop(),
              ),
              title: const Text('App Security PIN'),
            )
          : null,
      body: SafeArea(
        child: _isLoading
            ? Center(child: CircularProgressIndicator(color: hg.brand))
            : SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [hg.heroStart, hg.heroEnd],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: hg.heroBorderGlass, width: 1.2),
                        boxShadow: [
                          BoxShadow(
                            color: hg.brand.withValues(alpha: hg.isDark ? 0.28 : 0.22),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      alignment: Alignment.center,
                      child: HgDuotoneBadge(
                        icon: HgIcons.lockKeyDuotone,
                        color: hg.heroAccent,
                        background: Colors.transparent,
                        size: 56,
                        iconSize: 32,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTheme.display(
                        color: hg.ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: hg.inkSecondary,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 28),
                    AnimatedBuilder(
                      animation: _shakeOffset,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(_shakeOffset.value, 0),
                        child: child,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(4, (index) {
                          final filled = index < _enteredPin.length;
                          return AnimatedScale(
                            scale: filled ? 1.15 : 1.0,
                            duration: const Duration(milliseconds: 160),
                            curve: Curves.easeOutBack,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              margin: const EdgeInsets.symmetric(horizontal: 11),
                              width: 17,
                              height: 17,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: filled ? hg.brand : hg.surfaceTonal,
                                border: Border.all(
                                  color: filled ? hg.brand : hg.borderStrong,
                                  width: 2,
                                ),
                                boxShadow: filled
                                    ? [
                                        BoxShadow(
                                          color: hg.brand.withValues(alpha: 0.36),
                                          blurRadius: 10,
                                        ),
                                      ]
                                    : null,
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                    SizedBox(
                      height: 44,
                      child: Center(
                        child: _errorMessage != null || _isLockedOut
                            ? Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 5),
                                decoration: BoxDecoration(
                                  color: hg.dangerSoft,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: hg.dangerBorder),
                                ),
                                child: Text(
                                  _isLockedOut
                                      ? 'Too many attempts. Try again in ${_remainingLockSeconds}s.'
                                      : _errorMessage!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: hg.danger,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _buildKeypad(context),
                    const SizedBox(height: 18),
                    if (widget.mode == PinPageMode.setup)
                      TextButton(
                        key: const Key('skip_pin_setup_button'),
                        onPressed: _skipPinSetup,
                        child: const Text('Skip for Now'),
                      ),
                    if (widget.mode == PinPageMode.verify)
                      TextButton(
                        key: const Key('forgot_pin_relogin_button'),
                        onPressed: _forgotPinRelogin,
                        style: TextButton.styleFrom(foregroundColor: hg.inkSecondary),
                        child: const Text('Forgot PIN? Sign in with Password'),
                      ),
                    if (widget.mode == PinPageMode.manage &&
                        _hasExistingPin &&
                        _isCurrentPinVerified)
                      TextButton.icon(
                        key: const Key('remove_pin_button'),
                        onPressed: _removePin,
                        icon: Icon(HgIcons.trash, color: hg.danger, size: 18),
                        label: Text(
                          'Disable & Remove App PIN',
                          style: TextStyle(color: hg.danger, fontWeight: FontWeight.w700),
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildKeypad(BuildContext context) {
    final hg = context.hg;
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['', '0', 'back'],
    ];

    return Column(
      children: rows.map((row) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: row.map((keyLabel) {
              if (keyLabel.isEmpty) {
                return const SizedBox(width: 92, height: 66);
              }
              if (keyLabel == 'back') {
                return SizedBox(
                  width: 92,
                  height: 66,
                  child: IconButton(
                    onPressed: _onBackspace,
                    icon: Icon(Icons.backspace_outlined, color: hg.ink, size: 22),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9),
                child: Container(
                  width: 74,
                  height: 66,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: hg.cardShadow,
                  ),
                  child: ElevatedButton(
                    key: Key('pin_key_$keyLabel'),
                    onPressed: _isLockedOut ? null : () => _onDigitTap(keyLabel),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: hg.isDark ? hg.surfaceElevated : hg.surface,
                      foregroundColor: hg.ink,
                      elevation: 0,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                        side: BorderSide(color: hg.border),
                      ),
                    ),
                    child: Text(
                      keyLabel,
                      style: AppTheme.display(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: hg.ink,
                        tabular: true,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        );
      }).toList(),
    );
  }
}
