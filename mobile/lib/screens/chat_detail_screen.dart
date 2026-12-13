import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/chat_models.dart';
import '../state/chat_provider.dart';
import '../widgets/user_avatar.dart';
import 'location_picker_screen.dart';

class ChatDetailScreen extends ConsumerStatefulWidget {
  const ChatDetailScreen({super.key, required this.threadId});

  final String threadId;

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(chatThreadsProvider.notifier).markThreadRead(widget.threadId);
    });
  }

  @override
  void dispose() {
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 80), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _sendText() {
    final text = _inputController.text.trim();
    if (text.isEmpty) return;
    ref.read(chatThreadsProvider.notifier).sendText(widget.threadId, text);
    _inputController.clear();
    setState(() {});
    _scrollToBottom();
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    final picker = ImagePicker();
    final xfile = await picker.pickImage(source: source, imageQuality: 80, maxWidth: 1440);
    if (xfile == null || !mounted) return;
    ref.read(chatThreadsProvider.notifier).sendImage(widget.threadId, xfile.path);
    _scrollToBottom();
  }

  Future<void> _pickAndSendLocation() async {
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (picked == null || !mounted) return;
    final addr =
        'Manzil (${picked.latitude.toStringAsFixed(4)}, ${picked.longitude.toStringAsFixed(4)})';
    ref.read(chatThreadsProvider.notifier).sendLocation(
          widget.threadId,
          picked.latitude,
          picked.longitude,
          addr,
        );
    _scrollToBottom();
  }

  void _showAttachmentSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: isDark ? const Color(0xFF1A1F29) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEAF1FE),
                  child: Icon(PhosphorIconsRegular.image, color: Color(0xFF0B4DBB)),
                ),
                title: const Text('Galereyadan rasm yuborish', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendImage(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEAF1FE),
                  child: Icon(PhosphorIconsRegular.camera, color: Color(0xFF0B4DBB)),
                ),
                title: const Text('Kameradan rasmga olish', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE8F8EF),
                  child: Icon(PhosphorIconsRegular.mapPin, color: Color(0xFF15803D)),
                ),
                title: const Text('Joylashuv (manzil) yuborish', style: TextStyle(fontWeight: FontWeight.w600)),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendLocation();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _callPeer(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (clean.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: clean));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final threads = ref.watch(chatThreadsProvider);
    final thread = threads.where((t) => t.id == widget.threadId).firstOrNull;

    if (thread == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Suhbat')),
        body: const Center(child: Text('Suhbat topilmadi')),
      );
    }

    final hasText = _inputController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F131A) : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF141820) : Colors.white,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Stack(
              children: [
                _ChatAvatar(thread: thread, radius: 20),
                if (thread.isOnline)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: const Color(0xFF22C55E),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: isDark ? const Color(0xFF141820) : Colors.white,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    thread.peerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                  Text(
                    thread.isOnline ? 'Onlayn' : 'Oxirgi marta yaqinda',
                    style: TextStyle(
                      fontSize: 12,
                      color: thread.isOnline
                          ? const Color(0xFF16A34A)
                          : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(PhosphorIconsRegular.phone, size: 22),
            onPressed: () => _callPeer(thread.peerPhone),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (v) {
              if (v == 'archive') {
                ref.read(chatThreadsProvider.notifier).toggleArchive(thread.id);
                Navigator.of(context).pop();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'archive',
                child: Text(thread.archived ? 'Arxivdan chiqarish' : 'Arxivga o‘tkazish'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Order Summary Banner
          if (thread.orderTitle != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A2232) : const Color(0xFFF3F6FC),
                border: Border(
                  top: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
                  bottom: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: const BoxDecoration(
                      color: Color(0xFF0B4DBB),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(PhosphorIconsRegular.wrench, color: Colors.white, size: 20),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          thread.orderCode ?? 'Buyurtma',
                          style: const TextStyle(
                            color: Color(0xFF0B4DBB),
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                          ),
                        ),
                        Text(
                          thread.orderTitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: isDark ? Colors.white70 : const Color(0xFF475569),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (thread.orderStatusLabel != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE1ECFE),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        thread.orderStatusLabel!,
                        style: const TextStyle(
                          color: Color(0xFF0B4DBB),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(width: 6),
                  const Icon(Icons.chevron_right_rounded, size: 20, color: Color(0xFF64748B)),
                ],
              ),
            ),

          // Messages
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1F2633) : const Color(0xFFEFF3F8),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      'Bugun',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
                for (final msg in thread.messages) _MessageBubble(thread: thread, message: msg),
              ],
            ),
          ),

          // Input Bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF141820) : Colors.white,
                border: Border(
                  top: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2)),
                ),
              ),
              child: Row(
                children: [
                  Material(
                    color: isDark ? const Color(0xFF1E2430) : const Color(0xFFF3F6FA),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: _showAttachmentSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.add_rounded,
                          color: isDark ? Colors.white70 : const Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E2430) : const Color(0xFFF3F6FA),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: isDark ? Colors.white10 : const Color(0xFFE5EAF2),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              minLines: 1,
                              maxLines: 4,
                              onChanged: (_) => setState(() {}),
                              onSubmitted: (_) => _sendText(),
                              decoration: InputDecoration(
                                hintText: 'Xabar yozing...',
                                hintStyle: TextStyle(
                                  fontSize: 14,
                                  color: isDark ? Colors.white54 : const Color(0xFF64748B),
                                ),
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              PhosphorIconsRegular.smiley,
                              size: 22,
                              color: isDark ? Colors.white60 : const Color(0xFF475569),
                            ),
                            onPressed: () {
                              _inputController.text = '${_inputController.text}👍';
                              _inputController.selection = TextSelection.fromPosition(
                                TextPosition(offset: _inputController.text.length),
                              );
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: const Color(0xFF0B4DBB),
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: hasText
                          ? _sendText
                          : () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Ovozli xabar yuborish uchun matn yoki '+' orqali rasm/manzil yuboring"),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Center(
                          child: Icon(
                            hasText ? Icons.send_rounded : PhosphorIconsRegular.microphone,
                            color: Colors.white,
                            size: 21,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.thread, required this.message});

  final ChatThread thread;
  final ChatMessageItem message;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMe = message.isMe;
    final bubbleColor = isMe
        ? (isDark ? const Color(0xFF1B3A6B) : const Color(0xFFE5EEFE))
        : (isDark ? const Color(0xFF1C212B) : const Color(0xFFF3F6FA));
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final timeColor = isDark ? Colors.white54 : const Color(0xFF64748B);

    Widget content;
    if (message.type == ChatMessageType.location) {
      content = InkWell(
        onTap: () {
          if (message.latitude != null && message.longitude != null) {
            launchUrl(
              Uri.parse('https://maps.google.com/?q=${message.latitude},${message.longitude}'),
              mode: LaunchMode.externalApplication,
            );
          }
        },
        child: Container(
          constraints: const BoxConstraints(maxWidth: 270),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: bubbleColor,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                children: [
                  Container(
                    width: 82,
                    height: 54,
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCE7F7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Center(
                      child: Icon(Icons.location_on_rounded, color: Color(0xFF0B4DBB), size: 30),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Row(
                      children: [
                        Icon(PhosphorIconsRegular.mapPin, size: 16, color: textColor),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            message.locationAddress ?? 'Joylashuv',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: textColor,
                            ),
                          ),
                        ),
                        const Icon(Icons.chevron_right_rounded, size: 18),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              _TimeTickRow(time: message.timeLabel, isMe: isMe, color: timeColor),
            ],
          ),
        ),
      );
    } else if (message.type == ChatMessageType.image && message.imagePath != null) {
      final path = message.imagePath!;
      final Widget imgWidget = path.startsWith('assets/')
          ? Image.asset(path, width: 220, height: 140, fit: BoxFit.cover)
          : Image.file(File(path), width: 220, height: 140, fit: BoxFit.cover);

      content = Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: imgWidget,
                ),
                Positioned(
                  right: 8,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: _TimeTickRow(time: message.timeLabel, isMe: isMe, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          if (message.text != null && message.text!.isNotEmpty) ...[
            const SizedBox(height: 5),
            Container(
              constraints: const BoxConstraints(maxWidth: 250),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(message.text!, style: TextStyle(fontSize: 14, color: textColor, height: 1.35)),
                  const SizedBox(height: 3),
                  _TimeTickRow(time: message.timeLabel, isMe: isMe, color: timeColor),
                ],
              ),
            ),
          ],
        ],
      );
    } else {
      content = Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.72),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(isMe ? 16 : 4),
            bottomRight: Radius.circular(isMe ? 4 : 16),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              message.text ?? '',
              style: TextStyle(fontSize: 14, color: textColor, height: 1.35),
            ),
            const SizedBox(height: 4),
            _TimeTickRow(time: message.timeLabel, isMe: isMe, color: timeColor),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            _ChatAvatar(thread: thread, radius: 15),
            const SizedBox(width: 8),
          ],
          content,
        ],
      ),
    );
  }
}

class _TimeTickRow extends StatelessWidget {
  const _TimeTickRow({required this.time, required this.isMe, required this.color});

  final String time;
  final bool isMe;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(time, style: TextStyle(fontSize: 11, color: color)),
        if (isMe) ...[
          const SizedBox(width: 4),
          const Icon(Icons.done_all_rounded, size: 15, color: Color(0xFF0B4DBB)),
        ],
      ],
    );
  }
}

class _ChatAvatar extends StatelessWidget {
  const _ChatAvatar({required this.thread, required this.radius});

  final ChatThread thread;
  final double radius;

  @override
  Widget build(BuildContext context) {
    if (thread.avatarAsset != null) {
      return ClipOval(
        child: Image.asset(
          thread.avatarAsset!,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
        ),
      );
    }
    if (thread.avatarUrl != null && thread.avatarUrl!.isNotEmpty) {
      return UserAvatar(name: thread.peerName, url: thread.avatarUrl, radius: radius);
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFE6EFFD),
      child: Text(
        thread.initials,
        style: TextStyle(
          color: const Color(0xFF0B4DBB),
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.65,
        ),
      ),
    );
  }
}
