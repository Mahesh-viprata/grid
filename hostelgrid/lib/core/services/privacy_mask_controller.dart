import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Front-Desk Privacy Mask Mode (E3).
/// Lets owners/wardens mask sensitive Rupee totals (`₹•••••`) and tenant phone
/// numbers (`98••••••10`) with one tap when showing the screen to walk-ins or
/// parents at the reception desk. Resets safely to unmasked on app launch.
class PrivacyMaskController {
  PrivacyMaskController._();

  static final ValueNotifier<bool> isMasked = ValueNotifier<bool>(false);

  static void toggle() {
    HapticFeedback.selectionClick();
    isMasked.value = !isMasked.value;
  }

  static void setMasked(bool value) {
    isMasked.value = value;
  }

  static String money(String formatted, {bool? masked}) {
    final hide = masked ?? isMasked.value;
    if (!hide) return formatted;
    return '₹•••••';
  }

  static String phone(String rawPhone, {bool? masked}) {
    final hide = masked ?? isMasked.value;
    if (!hide) return rawPhone;
    final clean = rawPhone.trim();
    if (clean.length <= 4) return '••••';
    return '${clean.substring(0, 2)}••••••${clean.substring(clean.length - 2)}';
  }
}
