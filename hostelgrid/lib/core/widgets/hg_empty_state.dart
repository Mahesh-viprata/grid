import 'package:flutter/material.dart';
import 'package:phosphoricons_flutter/phosphoricons_flutter.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Calm, directive empty or error state with Outfit heading, layered medallion,
/// and active-voice primary CTA. Supports either Phosphor Duotone or standard IconData.
class HgEmptyState extends StatelessWidget {
  final IconData? icon;
  final PhosphorDuotoneIconData? duotoneIcon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color? accentColor;

  const HgEmptyState({
    super.key,
    this.icon,
    this.duotoneIcon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final tint = accentColor ?? hg.brand;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.11),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: tint.withValues(alpha: 0.22),
                  width: 1,
                ),
              ),
              alignment: Alignment.center,
              child: duotoneIcon != null
                  ? PhosphorIcon(
                      duotoneIcon!,
                      size: 32,
                      color: tint,
                      duotoneSecondaryOpacity: 0.30,
                    )
                  : Icon(
                      icon ?? PhosphorIconsRegular.sparkle,
                      size: 30,
                      color: tint,
                    ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: AppTheme.display(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: hg.ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.48,
                color: hg.inkSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
