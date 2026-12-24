import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Standard flagship modal bottom sheet helper.
/// Always presents on the root navigator (`useRootNavigator: true`) so sheets
/// cleanly cover the Floating Modern Dock, includes a tactile drag pill,
/// keyboard-safe bottom padding, and adaptive Light/Dark surface tokens.
Future<T?> showHgModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool isDismissible = true,
  bool enableDrag = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: isScrollControlled,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xFF090B12).withValues(alpha: 0.58),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (sheetContext) {
      final keyboardInset = MediaQuery.viewInsetsOf(sheetContext).bottom;
      final navInset = MediaQuery.viewPaddingOf(sheetContext).bottom;
      final bottomPad = keyboardInset > navInset ? keyboardInset : navInset;
      return Material(
        color: sheetContext.hg.surface,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          side: BorderSide(color: sheetContext.hg.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.only(bottom: bottomPad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4.5,
                decoration: BoxDecoration(
                  color: sheetContext.hg.borderStrong,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const SizedBox(height: 6),
              Flexible(child: builder(sheetContext)),
            ],
          ),
        ),
      );
    },
  );
}
