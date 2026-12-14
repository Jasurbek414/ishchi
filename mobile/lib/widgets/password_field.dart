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
    this.focusNode,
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
  final FocusNode? focusNode;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) {
    final isDense = widget.decoration?.isDense ?? false;
    final eyeButton = IconButton(
      icon: Icon(
        _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: isDense ? 19 : 22,
      ),
      padding: isDense ? EdgeInsets.zero : null,
      constraints: isDense ? const BoxConstraints(minWidth: 28, minHeight: 24) : null,
      visualDensity: isDense ? VisualDensity.compact : null,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      onPressed: () => setState(() => _obscured = !_obscured),
    );
    final effectiveDecoration = (widget.decoration ?? InputDecoration(labelText: widget.labelText)).copyWith(
      prefixIcon: widget.prefixIcon ?? widget.decoration?.prefixIcon,
      suffixIcon: eyeButton,
      suffixIconConstraints: isDense ? const BoxConstraints(minWidth: 28, minHeight: 24) : widget.decoration?.suffixIconConstraints,
    );

    return TextFormField(
      controller: widget.controller,
      focusNode: widget.focusNode,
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
