import 'package:flutter/material.dart';

/// Scrolls the first field that currently shows a validation error into view.
///
/// Call this right after a failed `formKey.currentState.validate()` so a user
/// who pressed the bottom "Next"/"Save" button can see which field (possibly
/// at the top of a long form) needs fixing.
void scrollToFirstFormError(BuildContext? formContext) {
  if (formContext == null) return;

  Element? firstError;
  void visit(Element element) {
    if (firstError != null) return;
    if (element is StatefulElement) {
      final state = element.state;
      if (state is FormFieldState && state.hasError) {
        firstError = element;
        return;
      }
    }
    element.visitChildElements(visit);
  }

  (formContext as Element).visitChildElements(visit);

  final target = firstError;
  if (target != null && target.mounted) {
    Scrollable.ensureVisible(
      target,
      alignment: 0.15,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }
}
