import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';

class HgFilterOption<T> {
  final T value;
  final String label;
  final int? count;
  final IconData? icon;
  final Color? accentColor;

  const HgFilterOption({
    required this.value,
    required this.label,
    this.count,
    this.icon,
    this.accentColor,
  });
}

/// Compact single-line horizontal filter strip with animated selection state,
/// haptic tap response, optional count pill, and guaranteed zero overflow.
class HgFilterBar<T> extends StatelessWidget {
  final List<HgFilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry padding;

  const HgFilterBar({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16),
  });

  @override
  Widget build(BuildContext context) {
    final hg = context.hg;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: options.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final opt = options[index];
          final isSelected = opt.value == selected;
          final activeBg = opt.accentColor ?? hg.brand;
          final onActive = activeBg.computeLuminance() > 0.45
              ? const Color(0xFF0A0D1A)
              : Colors.white;

          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onSelected(opt.value);
            },
            child: AnimatedContainer(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: isSelected ? activeBg : hg.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isSelected ? activeBg : hg.border,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (opt.icon != null) ...[
                    Icon(
                      opt.icon,
                      size: 15,
                      color: isSelected ? onActive : (opt.accentColor ?? hg.inkSecondary),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Text(
                    opt.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected ? onActive : hg.ink,
                    ),
                  ),
                  if (opt.count != null) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? onActive.withValues(alpha: 0.16)
                            : hg.surfaceTonal,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${opt.count}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isSelected ? onActive : hg.inkSecondary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
