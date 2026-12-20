import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:phosphor_flutter/phosphor_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/api_config.dart';
import '../models/chat_models.dart';
import '../models/enums.dart';
import '../state/auth_provider.dart';
import '../state/chat_provider.dart';
import '../widgets/chat_peer_profile_sheet.dart';
import '../widgets/chat_typing_label.dart';
import '../widgets/user_avatar.dart';
import 'location_picker_screen.dart';

class ChatDetailScreen extends ConsumerStatefulWidget {
  const ChatDetailScreen({super.key, required this.threadId});

  final int threadId;

  @override
  ConsumerState<ChatDetailScreen> createState() => _ChatDetailScreenState();
}

class _ChatDetailScreenState extends ConsumerState<ChatDetailScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final _inputFocus = FocusNode();

  ChatMessageItem? _replyingTo;
  ChatMessageItem? _editingMessage;
  bool _showEmojiBar = false;
  bool _sending = false;
  int _lastRenderedCount = 0;
  StateController<int?>? _activeThreadCtrl;

  static const _quickEmojis = <String>[
    '👍', '🤝', '👋', '✅', '👌', '🙏', '😊', '📍', '🔧', '⚡', '📅', '💬', '⭐', '❤️',
  ];

  @override
  void initState() {
    super.initState();
    _activeThreadCtrl = ref.read(activeChatThreadIdProvider.notifier);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _activeThreadCtrl?.state = widget.threadId;
      }
    });
  }

  @override
  void dispose() {
    final ctrl = _activeThreadCtrl;
    final tid = widget.threadId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (ctrl != null && ctrl.mounted && ctrl.state == tid) {
        ctrl.state = null;
      }
    });
    _inputController.dispose();
    _scrollController.dispose();
    _inputFocus.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 90), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _submitText() async {
    final text = _inputController.text.trim();
    if (text.isEmpty || _sending) return;

    final editing = _editingMessage;
    if (editing != null) {
      setState(() => _sending = true);
      try {
        await ref.read(chatMessagesProvider(widget.threadId).notifier).editMessage(editing.id, text);
        if (!mounted) return;
        setState(() {
          _editingMessage = null;
          _sending = false;
        });
        _inputController.clear();
        _scrollToBottom();
      } catch (e) {
        if (mounted) {
          setState(() => _sending = false);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
        }
      }
      return;
    }

    final replyId = _replyingTo?.id;
    _inputController.clear();
    setState(() => _replyingTo = null);
    _scrollToBottom();
    try {
      await ref.read(chatMessagesProvider(widget.threadId).notifier).sendText(
            text,
            replyToId: replyId,
          );
    } catch (e) {
      if (mounted) {
        if (_inputController.text.isEmpty) {
          _inputController.text = text;
        }
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    if (_sending) return;
    final picker = ImagePicker();
    XFile? xfile;
    try {
      xfile = await picker.pickImage(source: source, imageQuality: 82, maxWidth: 1440);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Kamera yoki galereyaga ruxsat berilmadi')),
        );
      }
      return;
    }
    if (xfile == null || !mounted) return;
    setState(() => _sending = true);
    try {
      await ref.read(chatMessagesProvider(widget.threadId).notifier).sendImage(
            xfile.path,
            replyToId: _replyingTo?.id,
          );
      if (!mounted) return;
      setState(() => _replyingTo = null);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Rasm yuborib bo'lmadi. Ruxsatlarni va internetni tekshiring."),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAndSendLocation() async {
    if (_sending) return;
    final picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );
    if (picked == null || !mounted) return;
    setState(() => _sending = true);
    try {
      final addr = 'Manzil (${picked.latitude.toStringAsFixed(4)}, ${picked.longitude.toStringAsFixed(4)})';
      await ref.read(chatMessagesProvider(widget.threadId).notifier).sendLocation(
            picked.latitude,
            picked.longitude,
            addr,
            replyToId: _replyingTo?.id,
          );
      if (!mounted) return;
      setState(() => _replyingTo = null);
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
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
        top: false,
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

  void _onMessageActions(ChatMessageItem msg, ChatThread? thread) {
    if (msg.deleted) return;
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(PhosphorIconsRegular.arrowBendUpLeft, color: Color(0xFF0B4DBB)),
              title: const Text('Javob berish'),
              onTap: () {
                Navigator.pop(ctx);
                setState(() {
                  _editingMessage = null;
                  _replyingTo = msg;
                });
                _inputFocus.requestFocus();
              },
            ),
            if (msg.text != null && msg.text!.isNotEmpty)
              ListTile(
                leading: const Icon(PhosphorIconsRegular.copy),
                title: const Text('Matnni nusxalash'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg.text!));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Nusxa olindi'), duration: Duration(seconds: 1)),
                  );
                },
              ),
            if (msg.isMe && msg.type == ChatMessageType.text)
              ListTile(
                leading: const Icon(PhosphorIconsRegular.pencilSimple),
                title: const Text('Tahrirlash'),
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() {
                    _replyingTo = null;
                    _editingMessage = msg;
                    _inputController.text = msg.text ?? '';
                  });
                  _inputFocus.requestFocus();
                },
              ),
            if (msg.isMe)
              ListTile(
                leading: const Icon(PhosphorIconsRegular.trash, color: Colors.red),
                title: const Text("Xabarni o'chirish", style: TextStyle(color: Colors.red)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await ref.read(chatMessagesProvider(widget.threadId).notifier).deleteMessage(msg.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _callPeer(String phone) async {
    final clean = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (clean.isEmpty) return;
    await launchUrl(Uri(scheme: 'tel', path: clean));
  }

  String _dayHeaderLabel(DateTime dt) {
    final local = dt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(local.year, local.month, local.day);
    final diff = today.difference(day).inDays;
    if (diff == 0) return 'Bugun';
    if (diff == 1) return 'Kecha';
    const months = ['yanvar', 'fevral', 'mart', 'aprel', 'may', 'iyun', 'iyul', 'avgust', 'sentabr', 'oktabr', 'noyabr', 'dekabr'];
    return '${local.day}-${months[local.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final threads = ref.watch(chatThreadsProvider).valueOrNull ?? const [];
    final thread = threads.where((t) => t.id == widget.threadId).firstOrNull;
    final messagesAsync = ref.watch(chatMessagesProvider(widget.threadId));
    final role = ref.watch(authNotifierProvider).role;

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
        title: thread == null
            ? const Text('Suhbat')
            : InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => showChatPeerProfileSheet(
                  context,
                  ref,
                  userId: thread.peerUserId,
                  fallbackName: thread.peerName,
                  fallbackAvatarUrl: thread.peerAvatarUrl,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Stack(
                        children: [
                          UserAvatar(name: thread.peerName, url: thread.peerAvatarUrl, radius: 20),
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
                            thread.peerTyping
                                ? const ChatTypingLabel(fontSize: 12)
                                : Text(
                                    (thread.peerUsername != null && thread.peerUsername!.isNotEmpty)
                                        ? '@${thread.peerUsername} • ${thread.lastSeenText}'
                                        : thread.lastSeenText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                ),
              ),
        actions: [
          if (thread != null && thread.peerPhone.isNotEmpty)
            IconButton(
              icon: const Icon(PhosphorIconsRegular.phone, size: 22),
              onPressed: () => _callPeer(thread.peerPhone),
            ),
          if (thread != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) async {
                if (v == 'archive') {
                  await ref.read(chatThreadsProvider.notifier).toggleArchive(thread.id);
                  if (context.mounted) Navigator.of(context).pop();
                } else if (v == 'refresh') {
                  await ref.read(chatMessagesProvider(widget.threadId).notifier).refreshSilently();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'archive',
                  child: Text(thread.archived ? 'Arxivdan chiqarish' : "Arxivga o'tkazish"),
                ),
                const PopupMenuItem(
                  value: 'refresh',
                  child: Text('Yangilash'),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          // Order Summary Banner
          if (thread != null && thread.orderTitle != null && thread.orderTitle!.isNotEmpty)
            InkWell(
              onTap: thread.jobId == null
                  ? null
                  : () {
                      if (role == UserRole.employer) {
                        context.push('/employer/jobs/${thread.jobId}/manage');
                      } else {
                        context.push('/worker/jobs/${thread.jobId}');
                      }
                    },
              child: Container(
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
                      width: 38,
                      height: 38,
                      decoration: const BoxDecoration(
                        color: Color(0xFF0B4DBB),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: Icon(PhosphorIconsRegular.wrench, color: Colors.white, size: 19),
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
                              fontSize: 13,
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
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE1ECFE),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          thread.orderStatusLabel!,
                          style: const TextStyle(
                            color: Color(0xFF0B4DBB),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    if (thread.jobId != null) ...[
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right_rounded, size: 20, color: Color(0xFF64748B)),
                    ],
                  ],
                ),
              ),
            ),

          // Messages List
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Xabarlarni yuklab bo\'lmadi: $e'),
                    const SizedBox(height: 10),
                    ElevatedButton(
                      onPressed: () => ref.read(chatMessagesProvider(widget.threadId).notifier).load(),
                      child: const Text('Qayta urinish'),
                    ),
                  ],
                ),
              ),
              data: (messages) {
                if (messages.length != _lastRenderedCount) {
                  _lastRenderedCount = messages.length;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_scrollController.hasClients) {
                      _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
                    }
                  });
                }

                if (messages.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            PhosphorIconsRegular.chatTeardropText,
                            size: 46,
                            color: isDark ? Colors.white24 : const Color(0xFFCBD5E1),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Suhbatni boshlang',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : const Color(0xFF334155),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Buyurtma tafsilotlari, manzil yoki rasm yuborishingiz mumkin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? Colors.white54 : const Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                  itemCount: messages.length,
                  itemBuilder: (_, i) {
                    final msg = messages[i];
                    final prev = i > 0 ? messages[i - 1] : null;
                    final showDayDivider = prev == null ||
                        prev.createdAt.toLocal().day != msg.createdAt.toLocal().day ||
                        prev.createdAt.toLocal().month != msg.createdAt.toLocal().month ||
                        prev.createdAt.toLocal().year != msg.createdAt.toLocal().year;

                    return Column(
                      children: [
                        if (showDayDivider)
                          Center(
                            child: Container(
                              margin: const EdgeInsets.symmetric(vertical: 10),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF1F2633) : const Color(0xFFEFF3F8),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Text(
                                _dayHeaderLabel(msg.createdAt),
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                        _MessageBubble(
                          peerName: thread?.peerName ?? 'Foydalanuvchi',
                          peerAvatarUrl: thread?.peerAvatarUrl,
                          message: msg,
                          onLongPress: () => _onMessageActions(msg, thread),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // Reply / Edit Banner
          if (_replyingTo != null || _editingMessage != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A2232) : const Color(0xFFF3F6FC),
                border: Border(top: BorderSide(color: isDark ? Colors.white10 : const Color(0xFFE5EAF2))),
              ),
              child: Row(
                children: [
                  Container(width: 3, height: 32, color: const Color(0xFF0B4DBB)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _editingMessage != null ? 'Xabarni tahrirlash' : 'Javob berish',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF0B4DBB),
                          ),
                        ),
                        Text(
                          _editingMessage?.text ??
                              _replyingTo?.text ??
                              (_replyingTo?.type == ChatMessageType.image ? '📷 Rasm' : '📍 Joylashuv'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12.5, color: isDark ? Colors.white70 : const Color(0xFF475569)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => setState(() {
                      if (_editingMessage != null) _inputController.clear();
                      _replyingTo = null;
                      _editingMessage = null;
                    }),
                  ),
                ],
              ),
            ),

          // Quick Emoji Strip
          if (_showEmojiBar)
            Container(
              height: 46,
              color: isDark ? const Color(0xFF141820) : const Color(0xFFF8FAFC),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: _quickEmojis.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) => GestureDetector(
                  onTap: () {
                    _inputController.text = '${_inputController.text}${_quickEmojis[i]}';
                    _inputController.selection = TextSelection.fromPosition(
                      TextPosition(offset: _inputController.text.length),
                    );
                    setState(() {});
                  },
                  child: Center(
                    child: Text(_quickEmojis[i], style: const TextStyle(fontSize: 22)),
                  ),
                ),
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
                    color: isDark ? const Color(0xFF1F2633) : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _sending ? null : _showAttachmentSheet,
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: _sending
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Icon(
                                Icons.add_rounded,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                size: 24,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1A1F29) : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _inputController,
                              focusNode: _inputFocus,
                              minLines: 1,
                              maxLines: 4,
                              onChanged: (val) {
                                setState(() {});
                                ref.read(chatMessagesProvider(widget.threadId).notifier).onTextChanged(val);
                              },
                              textInputAction: TextInputAction.send,
                              onSubmitted: (_) => _submitText(),
                              decoration: const InputDecoration(
                                hintText: 'Xabar yozing...',
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              PhosphorIconsRegular.smiley,
                              color: _showEmojiBar
                                  ? const Color(0xFF0B4DBB)
                                  : (isDark ? Colors.white60 : const Color(0xFF64748B)),
                            ),
                            onPressed: () => setState(() => _showEmojiBar = !_showEmojiBar),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: const Color(0xFF0B4DBB),
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: hasText ? _submitText : () => _pickAndSendLocation(),
                      child: SizedBox(
                        width: 44,
                        height: 44,
                        child: Icon(
                          hasText ? Icons.send_rounded : PhosphorIconsRegular.mapPin,
                          color: Colors.white,
                          size: 21,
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
  const _MessageBubble({
    required this.peerName,
    required this.peerAvatarUrl,
    required this.message,
    required this.onLongPress,
  });

  final String peerName;
  final String? peerAvatarUrl;
  final ChatMessageItem message;
  final VoidCallback onLongPress;

  String? _resolveMediaUrl(String? path) {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    final base = ApiConfig.baseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    return '$base$path';
  }

  Future<void> _openMapLocation(BuildContext context) async {
    if (message.latitude == null || message.longitude == null) return;
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${message.latitude},${message.longitude}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _openFullImage(BuildContext context, String imageUrl) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: CachedNetworkImage(imageUrl: imageUrl, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 28),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMe = message.isMe;
    final bubbleColor = isMe
        ? (isDark ? const Color(0xFF1E3A5F) : const Color(0xFFE6F0FF))
        : (isDark ? const Color(0xFF1E2430) : const Color(0xFFF3F5F8));
    final textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final metaColor = isDark ? Colors.white54 : const Color(0xFF64748B);
    final maxW = MediaQuery.sizeOf(context).width * 0.76;

    Widget content;
    if (message.deleted) {
      content = _BubbleShell(
        color: bubbleColor,
        maxWidth: maxW,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.block_rounded, size: 15, color: metaColor),
            const SizedBox(width: 6),
            Text(
              "Xabar o'chirildi",
              style: TextStyle(fontSize: 13.5, fontStyle: FontStyle.italic, color: metaColor),
            ),
          ],
        ),
      );
    } else if (message.type == ChatMessageType.location) {
      content = InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _openMapLocation(context),
        child: _BubbleShell(
          color: bubbleColor,
          maxWidth: maxW,
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE2E8F0),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.black12),
                    ),
                    child: const Center(
                      child: Icon(Icons.location_on_rounded, color: Color(0xFF0B4DBB), size: 28),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      message.locationAddress ?? 'Yuborilgan manzil',
                      style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: textColor, height: 1.25),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, size: 18, color: metaColor),
                ],
              ),
              const SizedBox(height: 4),
              _TimeTickRow(message: message, metaColor: metaColor),
            ],
          ),
        ),
      );
    } else if (message.type == ChatMessageType.image) {
      final imageUrl = _resolveMediaUrl(message.mediaUrl);
      content = _BubbleShell(
        color: bubbleColor,
        maxWidth: maxW,
        padding: const EdgeInsets.all(6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (imageUrl != null)
              GestureDetector(
                onTap: () => _openFullImage(context, imageUrl),
                child: Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: CachedNetworkImage(
                        imageUrl: imageUrl,
                        width: maxW - 14,
                        height: 175,
                        fit: BoxFit.cover,
                        placeholder: (_, __) => Container(
                          width: maxW - 14,
                          height: 175,
                          color: Colors.black12,
                          child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        ),
                        errorWidget: (_, __, ___) => const SizedBox(
                          height: 100,
                          child: Center(child: Icon(Icons.broken_image_outlined)),
                        ),
                      ),
                    ),
                    if (message.text == null || message.text!.isEmpty)
                      Positioned(
                        right: 8,
                        bottom: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.58),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: _TimeTickRow(message: message, metaColor: Colors.white),
                        ),
                      ),
                  ],
                ),
              ),
            if (message.text != null && message.text!.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(message.text!, style: TextStyle(fontSize: 14, color: textColor, height: 1.3)),
                    const SizedBox(height: 3),
                    Align(
                      alignment: Alignment.centerRight,
                      widthFactor: 1.0,
                      child: _TimeTickRow(message: message, metaColor: metaColor),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      );
    } else {
      content = _BubbleShell(
        color: bubbleColor,
        maxWidth: maxW,
        child: IntrinsicWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (message.replyToId != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: (isDark ? Colors.white : const Color(0xFF0B4DBB)).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(8),
                    border: const Border(left: BorderSide(color: Color(0xFF0B4DBB), width: 3)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        message.replyToSenderName ?? '',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: Color(0xFF0B4DBB)),
                      ),
                      Text(
                        message.replyToPreview ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: metaColor),
                      ),
                    ],
                  ),
                ),
              Text(
                message.text ?? '',
                style: TextStyle(fontSize: 14.5, color: textColor, height: 1.32),
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                widthFactor: 1.0,
                child: _TimeTickRow(message: message, metaColor: metaColor),
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Row(
          mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!isMe) ...[
              UserAvatar(name: peerName, url: peerAvatarUrl, radius: 14),
              const SizedBox(width: 8),
            ],
            content,
          ],
        ),
      ),
    );
  }
}

class _BubbleShell extends StatelessWidget {
  const _BubbleShell({
    required this.color,
    required this.maxWidth,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
  });

  final Color color;
  final double maxWidth;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('chat_bubble_shell'),
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: padding,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

class _TimeTickRow extends StatelessWidget {
  const _TimeTickRow({required this.message, required this.metaColor});

  final ChatMessageItem message;
  final Color metaColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.edited) ...[
          Text('tahrirlandi • ', style: TextStyle(fontSize: 10.5, color: metaColor)),
        ],
        Text(
          message.timeLabel,
          style: TextStyle(fontSize: 11, color: metaColor, fontWeight: FontWeight.w500),
        ),
        if (message.isMe) ...[
          const SizedBox(width: 4),
          Icon(
            message.isRead ? Icons.done_all_rounded : Icons.done_rounded,
            size: 15,
            color: message.isRead ? const Color(0xFF0B4DBB) : metaColor,
          ),
        ],
      ],
    );
  }
}
