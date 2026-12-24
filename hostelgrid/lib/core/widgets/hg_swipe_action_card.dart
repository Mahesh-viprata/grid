import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class HgSwipeAction {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTrigger;

  const HgSwipeAction({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTrigger,
  });
}

/// Pure-Flutter bidirectional swipe action wrapper (no third-party dependency).
/// Swiping right triggers [startAction]; swiping left triggers [endAction],
/// with haptic threshold feedback and automatic spring-back (never dismisses the row).
class HgSwipeActionCard extends StatelessWidget {
  final Key dismissKey;
  final Widget child;
  final HgSwipeAction? startAction;
  final HgSwipeAction? endAction;
  final double borderRadius;

  const HgSwipeActionCard({
    super.key,
    required this.dismissKey,
    required this.child,
    this.startAction,
    this.endAction,
    this.borderRadius = 16,
  });

  @override
  Widget build(BuildContext context) {
    if (startAction == null && endAction == null) return child;

    final direction = startAction != null && endAction != null
        ? DismissDirection.horizontal
        : (startAction != null
            ? DismissDirection.startToEnd
            : DismissDirection.endToStart);

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Dismissible(
        key: dismissKey,
        direction: direction,
        dismissThresholds: const {
          DismissDirection.startToEnd: 0.28,
          DismissDirection.endToStart: 0.28,
        },
        movementDuration: const Duration(milliseconds: 220),
        confirmDismiss: (dir) async {
          HapticFeedback.mediumImpact();
          if (dir == DismissDirection.startToEnd) {
            startAction?.onTrigger();
          } else if (dir == DismissDirection.endToStart) {
            endAction?.onTrigger();
          }
          // Always snap back cleanly; action opens modal/intent without removing item.
          return false;
        },
        background: startAction != null
            ? _SwipeBackdrop(action: startAction!, alignment: Alignment.centerLeft)
            : const SizedBox.shrink(),
        secondaryBackground: endAction != null
            ? _SwipeBackdrop(action: endAction!, alignment: Alignment.centerRight)
            : const SizedBox.shrink(),
        child: child,
      ),
    );
  }
}

class _SwipeBackdrop extends StatelessWidget {
  final HgSwipeAction action;
  final Alignment alignment;

  const _SwipeBackdrop({required this.action, required this.alignment});

  @override
  Widget build(BuildContext context) {
    final isLeft = alignment == Alignment.centerLeft;
    return Container(
      color: action.color,
      padding: const EdgeInsets.symmetric(horizontal: 22),
      alignment: alignment,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isLeft) ...[
            Text(
              action.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
          ],
          Icon(action.icon, color: Colors.white, size: 20),
          if (isLeft) ...[
            const SizedBox(width: 8),
            Text(
              action.label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
