import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/chat_models.dart';

class ChatNotifier extends StateNotifier<List<ChatThread>> {
  ChatNotifier() : super(_initialThreads);

  static const _initialThreads = <ChatThread>[
    ChatThread(
      id: 'behzod',
      peerName: 'Behzod Nazarov',
      peerPhone: '+998977034344',
      avatarAsset: 'assets/avatars/avatar_worker_1.png',
      isOnline: true,
      orderCode: 'Buyurtma #4587',
      orderTitle: 'Konditsioner tozalash',
      orderStatusLabel: 'Jarayonda',
      category: ChatCategory.orders,
      lastMessagePreview: "Konditsioner tozalash bo'yicha kelishsak...",
      timeLabel: '18:32',
      unreadCount: 2,
      messages: [
        ChatMessageItem(
          id: 'm1',
          isMe: false,
          type: ChatMessageType.text,
          text: "Assalomu alaykum, Jasurbek! Konditsioner tozalash bo'yicha kelishsak, qachon qulay?",
          timeLabel: '14:20',
        ),
        ChatMessageItem(
          id: 'm2',
          isMe: true,
          type: ChatMessageType.text,
          text: "Va alaykum assalom! Ertaga soat 10:00 ga kelishingiz mumkinmi?",
          timeLabel: '14:26',
        ),
        ChatMessageItem(
          id: 'm3',
          isMe: false,
          type: ChatMessageType.text,
          text: "Ha, albatta. Manzil o'sha-chi?",
          timeLabel: '14:28',
        ),
        ChatMessageItem(
          id: 'm4',
          isMe: true,
          type: ChatMessageType.location,
          locationAddress: "Namangan tumani, Yuksalish ko'chasi, 12-uy",
          latitude: 41.0011,
          longitude: 71.6726,
          timeLabel: '14:29',
        ),
        ChatMessageItem(
          id: 'm5',
          isMe: false,
          type: ChatMessageType.text,
          text: "Tushunarli, ertaga 10:00 da manzilda bo'laman. Kerakli jihozlar menda bor.",
          timeLabel: '14:31',
        ),
        ChatMessageItem(
          id: 'm6',
          isMe: true,
          type: ChatMessageType.image,
          imagePath: 'assets/avatars/avatar_mechanic.png',
          text: "Mana, shunday model. Filtrlarini ham tozalash kerak.",
          timeLabel: '14:33',
        ),
        ChatMessageItem(
          id: 'm7',
          isMe: false,
          type: ChatMessageType.text,
          text: "Mayli, hammasini tozalab, tekshiraman. Taxminan 1–1,5 soat vaqt ketadi.",
          timeLabel: '14:34',
        ),
      ],
    ),
    ChatThread(
      id: 'nafisa',
      peerName: 'Nafisa Mirzabdillayeva',
      peerPhone: '+998916823897',
      isOnline: true,
      orderCode: 'Buyurtma #4582',
      orderTitle: 'Uy tozalash xizmati',
      orderStatusLabel: 'Faol',
      category: ChatCategory.orders,
      lastMessagePreview: 'Ertaga soat 10:00 ga ustani yubora olasizmi?',
      timeLabel: '17:20',
      unreadCount: 1,
      messages: [
        ChatMessageItem(
          id: 'n1',
          isMe: false,
          type: ChatMessageType.text,
          text: 'Ertaga soat 10:00 ga ustani yubora olasizmi?',
          timeLabel: '17:20',
        ),
      ],
    ),
    ChatThread(
      id: 'izzat',
      peerName: 'Izzat Orifjonov',
      peerPhone: '+998878117939',
      avatarAsset: 'assets/avatars/avatar_electrician.png',
      isOnline: false,
      orderCode: 'Xizmat so‘rovi',
      orderTitle: 'Elektrik montaj ishlari',
      orderStatusLabel: 'Faol',
      category: ChatCategory.services,
      lastMessagePreview: "Rasm jo'natildi",
      lastMessageIsImage: true,
      timeLabel: '16:05',
      unreadCount: 0,
      messages: [
        ChatMessageItem(
          id: 'i1',
          isMe: false,
          type: ChatMessageType.text,
          text: "Assalomu alaykum, elektr shitining rasmini jo'natdim.",
          timeLabel: '16:05',
        ),
      ],
    ),
    ChatThread(
      id: 'xushnud',
      peerName: 'Xushnud Yuldashev',
      peerPhone: '+998901234567',
      isOnline: false,
      orderTitle: 'Santexnika ta’miri',
      orderStatusLabel: 'Faol',
      category: ChatCategory.services,
      lastMessagePreview: "Narx bo'yicha yana kelisha olamizmi?",
      timeLabel: '14:18',
      unreadCount: 0,
      messages: [
        ChatMessageItem(
          id: 'x1',
          isMe: false,
          type: ChatMessageType.text,
          text: "Narx bo'yicha yana kelisha olamizmi?",
          timeLabel: '14:18',
        ),
      ],
    ),
    ChatThread(
      id: 'akmal',
      peerName: "Akmal Jo'rayev",
      peerPhone: '+998931112233',
      avatarAsset: 'assets/avatars/avatar_painter.png',
      isOnline: false,
      orderCode: 'Buyurtma #4510',
      orderTitle: "Ta'mirlash va bo'yash",
      orderStatusLabel: 'Yakunlangan',
      category: ChatCategory.orders,
      lastMessagePreview: 'Buyurtma bajarildi, rahmat!',
      lastMessageDeliveredByMe: true,
      timeLabel: 'Kecha',
      unreadCount: 0,
      messages: [
        ChatMessageItem(
          id: 'a1',
          isMe: true,
          type: ChatMessageType.text,
          text: 'Buyurtma bajarildi, rahmat!',
          timeLabel: 'Kecha',
        ),
      ],
    ),
    ChatThread(
      id: 'dilshod',
      peerName: 'Dilshod Saidov',
      peerPhone: '+998945556677',
      isOnline: false,
      orderTitle: 'Qulf ochish xizmati',
      category: ChatCategory.services,
      lastMessagePreview: 'Usta bugun yetib boradimi?',
      lastMessageDeliveredByMe: true,
      timeLabel: 'Kecha',
      unreadCount: 0,
      messages: [
        ChatMessageItem(
          id: 'd1',
          isMe: true,
          type: ChatMessageType.text,
          text: 'Usta bugun yetib boradimi?',
          timeLabel: 'Kecha',
        ),
      ],
    ),
    ChatThread(
      id: 'sardor',
      peerName: 'Sardor Yusupov',
      peerPhone: '+998998887766',
      avatarAsset: 'assets/avatars/avatar_businessman.png',
      isOnline: false,
      orderTitle: 'Hujjatlar',
      category: ChatCategory.orders,
      lastMessagePreview: 'Hujjatlarni yubordim.',
      lastMessageDeliveredByMe: true,
      timeLabel: '10 dek',
      unreadCount: 0,
      messages: [
        ChatMessageItem(
          id: 's1',
          isMe: true,
          type: ChatMessageType.text,
          text: 'Hujjatlarni yubordim.',
          timeLabel: '10 dek',
        ),
      ],
    ),
  ];

  void markThreadRead(String threadId) {
    state = [
      for (final t in state)
        if (t.id == threadId && t.unreadCount > 0) t.copyWith(unreadCount: 0) else t,
    ];
  }

  void markAllRead() {
    state = [
      for (final t in state)
        if (t.unreadCount > 0) t.copyWith(unreadCount: 0) else t,
    ];
  }

  void toggleArchive(String threadId) {
    state = [
      for (final t in state)
        if (t.id == threadId) t.copyWith(archived: !t.archived) else t,
    ];
  }

  void sendText(String threadId, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final msg = ChatMessageItem(
      id: 'msg_${now.microsecondsSinceEpoch}',
      isMe: true,
      type: ChatMessageType.text,
      text: trimmed,
      timeLabel: timeStr,
    );
    _appendMessage(threadId, msg, preview: trimmed, timeLabel: timeStr);
  }

  void sendImage(String threadId, String path, {String? caption}) {
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final msg = ChatMessageItem(
      id: 'img_${now.microsecondsSinceEpoch}',
      isMe: true,
      type: ChatMessageType.image,
      imagePath: path,
      text: caption,
      timeLabel: timeStr,
    );
    _appendMessage(
      threadId,
      msg,
      preview: caption?.isNotEmpty == true ? caption! : "Rasm jo'natildi",
      isImage: true,
      timeLabel: timeStr,
    );
  }

  void sendLocation(String threadId, double lat, double lng, String address) {
    final now = DateTime.now();
    final timeStr = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final msg = ChatMessageItem(
      id: 'loc_${now.microsecondsSinceEpoch}',
      isMe: true,
      type: ChatMessageType.location,
      locationAddress: address,
      latitude: lat,
      longitude: lng,
      timeLabel: timeStr,
    );
    _appendMessage(threadId, msg, preview: '📍 $address', timeLabel: timeStr);
  }

  void _appendMessage(
    String threadId,
    ChatMessageItem msg, {
    required String preview,
    required String timeLabel,
    bool isImage = false,
  }) {
    state = [
      for (final t in state)
        if (t.id == threadId)
          t.copyWith(
            lastMessagePreview: preview,
            lastMessageIsImage: isImage,
            lastMessageDeliveredByMe: true,
            timeLabel: timeLabel,
            unreadCount: 0,
            messages: [...t.messages, msg],
          )
        else
          t,
    ];
  }

  /// Opens an existing thread for a worker/employer or creates a new one dynamically.
  String openOrCreateThread({
    required String peerId,
    required String peerName,
    required String peerPhone,
    String? avatarUrl,
    String? orderTitle,
  }) {
    final existing = state.where((t) => t.id == peerId).firstOrNull;
    if (existing != null) return existing.id;
    final thread = ChatThread(
      id: peerId,
      peerName: peerName,
      peerPhone: peerPhone,
      avatarUrl: avatarUrl,
      isOnline: true,
      orderTitle: orderTitle ?? 'Mutaxassis bilan suhbat',
      orderStatusLabel: 'Faol',
      category: ChatCategory.services,
      lastMessagePreview: 'Suhbat boshlandi',
      timeLabel: 'Hozir',
      unreadCount: 0,
      messages: const [],
    );
    state = [thread, ...state];
    return thread.id;
  }
}

final chatThreadsProvider = StateNotifierProvider<ChatNotifier, List<ChatThread>>(
  (ref) => ChatNotifier(),
);

final totalUnreadMessagesProvider = Provider<int>((ref) {
  final threads = ref.watch(chatThreadsProvider);
  return threads.where((t) => !t.archived).fold<int>(0, (sum, t) => sum + t.unreadCount);
});
