import 'dart:async';

import 'package:flutter/material.dart';

/// Smooth Telegram-style animated `yozmoqda...` typing indicator shared between
/// thread rows and the chat detail header.
class ChatTypingLabel extends StatefulWidget {
  const ChatTypingLabel({
    super.key,
    this.fontSize = 12.5,
  });

  final double fontSize;

  @override
  State<ChatTypingLabel> createState() => _ChatTypingLabelState();
}

class _ChatTypingLabelState extends State<ChatTypingLabel> {
  late final Timer _timer;
  int _dots = 1;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 420), (_) {
      if (mounted) {
        setState(() => _dots = (_dots % 3) + 1);
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = isDark ? const Color(0xFF60A5FA) : const Color(0xFF0B4DBB);
    return Text(
      'yozmoqda${'.' * _dots}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: widget.fontSize,
        fontWeight: FontWeight.w600,
        color: color,
      ),
    );
  }
}
