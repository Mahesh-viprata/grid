import 'package:flutter/material.dart';
import '../utils/app_currency.dart';

/// Smooth count-up text for KPI totals and Indian Rupee figures.
/// Automatically respects `MediaQuery.disableAnimations`.
class HgAnimatedCounter extends StatelessWidget {
  final num value;
  final TextStyle style;
  final bool isCurrency;
  final String prefix;
  final String suffix;
  final Duration duration;

  const HgAnimatedCounter({
    super.key,
    required this.value,
    required this.style,
    this.isCurrency = false,
    this.prefix = '',
    this.suffix = '',
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  Widget build(BuildContext context) {
    final target = value.toDouble();
    final disableAnim = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: disableAnim ? target : 0, end: target),
      duration: disableAnim ? Duration.zero : duration,
      curve: Curves.easeOutCubic,
      builder: (context, animatedVal, _) {
        final formatted = isCurrency
            ? AppCurrency.format(animatedVal.round())
            : '${animatedVal.round()}';
        return Text(
          '$prefix$formatted$suffix',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        );
      },
    );
  }
}
