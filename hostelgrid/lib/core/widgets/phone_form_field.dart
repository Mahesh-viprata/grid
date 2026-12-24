import 'package:flutter/material.dart';
import '../utils/validators.dart';

/// Common phone number field for the whole app.
///
/// Validation timing (so the user sees problems without pressing a button):
/// 1. While typing the first time: no error is shown (avoids an error
///    flashing after the very first digit).
/// 2. When the user leaves the field (focus lost): the number is validated
///    and the error appears inline right away.
/// 3. After that first blur: the field re-validates on every edit, so the
///    error clears as soon as the number becomes valid.
///
/// Rules come from [Validators.validatePhone]: exactly 10 digits, starting
/// with 5, 6, 7, 8 or 9.
class PhoneFormField extends StatefulWidget {
  final TextEditingController controller;
  final InputDecoration decoration;
  final bool isRequired;
  final String? fieldName;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final TextStyle? style;

  const PhoneFormField({
    super.key,
    required this.controller,
    required this.decoration,
    this.isRequired = true,
    this.fieldName,
    this.focusNode,
    this.onChanged,
    this.style,
  });

  @override
  State<PhoneFormField> createState() => _PhoneFormFieldState();
}

class _PhoneFormFieldState extends State<PhoneFormField> {
  final GlobalKey<FormFieldState<String>> _fieldKey = GlobalKey<FormFieldState<String>>();
  late FocusNode _focusNode;
  bool _ownsFocusNode = false;
  bool _hasBlurred = false;

  @override
  void initState() {
    super.initState();
    _attachFocusNode();
  }

  @override
  void didUpdateWidget(covariant PhoneFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      _detachFocusNode();
      _attachFocusNode();
    }
  }

  void _attachFocusNode() {
    _ownsFocusNode = widget.focusNode == null;
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChanged);
  }

  void _detachFocusNode() {
    _focusNode.removeListener(_onFocusChanged);
    if (_ownsFocusNode) _focusNode.dispose();
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus || !mounted) return;
    // User left the field: validate now and keep validating live afterwards.
    if (!_hasBlurred) setState(() => _hasBlurred = true);
    _fieldKey.currentState?.validate();
  }

  @override
  void dispose() {
    _detachFocusNode();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      key: _fieldKey,
      controller: widget.controller,
      focusNode: _focusNode,
      style: widget.style,
      keyboardType: TextInputType.phone,
      maxLength: 10,
      inputFormatters: Validators.phoneInputFormatters,
      autovalidateMode: _hasBlurred ? AutovalidateMode.onUserInteraction : AutovalidateMode.disabled,
      onChanged: widget.onChanged,
      decoration: widget.decoration,
      validator: (v) => Validators.validatePhone(
        v,
        isRequired: widget.isRequired,
        fieldName: widget.fieldName,
      ),
    );
  }
}
