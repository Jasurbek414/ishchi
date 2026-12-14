import 'package:flutter/material.dart';

/// Password input with a show/hide toggle.
///
/// Every password field in the app used a bare `obscureText: true`, which left users no way to
/// check what they typed - the most common cause of "my password doesn't work" on a phone keyboard.
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.labelText,
    this.validator,
    this.textInputAction,
    this.onFieldSubmitted,
    this.autofillHints,
    this.prefixIcon,
    this.decoration,
    this.onChanged,
  });

  final TextEditingController controller;
  final String labelText;
  final String? Function(String?)? validator;
  final TextInputAction? textInputAction;
  final void Function(String)? onFieldSubmitted;
  final Iterable<String>? autofillHints;
  final Widget? prefixIcon;
  final InputDecoration? decoration;
  final ValueChanged<String>? onChanged;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final eyeButton = IconButton(
      icon: Icon(_obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined),
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      onPressed: () => setState(() => _obscured = !_obscured),
    );
    final effectiveDecoration = (widget.decoration ?? InputDecoration(labelText: widget.labelText)).copyWith(
      prefixIcon: widget.prefixIcon ?? widget.decoration?.prefixIcon,
      suffixIcon: eyeButton,
    );

    return TextFormField(
      controller: widget.controller,
      obscureText: _obscured,
      validator: widget.validator,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onFieldSubmitted,
      onChanged: widget.onChanged,
      autofillHints: widget.autofillHints,
      decoration: effectiveDecoration,
    );
  }
}
