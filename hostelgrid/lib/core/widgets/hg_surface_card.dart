import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Unified elevated architectural surface card with whisper hairline border,
/// soft dual-layer ambient shadow, adaptive Light/Dark surface, and optional
/// semantic left accent rail.
class HgSurfaceCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;
  final Color? accentRailColor;
  final double borderRadius;
  final bool tonal;
  final bool elevated;

  const HgSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin,
    this.color,
    this.borderColor,
    this.accentRailColor,
    this.borderRadius = 15,
    this.tonal = false,
    this.elevated = true,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final bg = color ?? (tonal ? hg.surfaceTonal : hg.surface);
    final border = borderColor ?? hg.border;

    Widget inner = Padding(padding: padding, child: child);
    if (accentRailColor != null) {
      inner = Container(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: accentRailColor!, width: 3.5),
          ),
        ),
        child: inner,
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: border, width: 1),
        boxShadow: (elevated && !tonal) ? hg.cardShadow : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: inner,
    );
  }
}
