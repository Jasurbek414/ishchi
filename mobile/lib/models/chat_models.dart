enum ChatCategory { all, orders, services, archived }

enum ChatMessageType { text, image, location }

class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.isMe,
    required this.type,
    this.text,
    this.imagePath,
    this.locationAddress,
    this.latitude,
    this.longitude,
    required this.timeLabel,
    this.isRead = true,
  });

  final String id;
  final bool isMe;
  final ChatMessageType type;
  final String? text;
  final String? imagePath;
  final String? locationAddress;
  final double? latitude;
  final double? longitude;
  final String timeLabel;
  final bool isRead;
}

class ChatThread {
  const ChatThread({
    required this.id,
    required this.peerName,
    required this.peerPhone,
    this.avatarAsset,
    this.avatarUrl,
    required this.isOnline,
    this.orderCode,
    this.orderTitle,
    this.orderStatusLabel,
    required this.category,
    required this.lastMessagePreview,
    this.lastMessageIsImage = false,
    this.lastMessageDeliveredByMe = false,
    required this.timeLabel,
    required this.unreadCount,
    this.archived = false,
    required this.messages,
  });

  final String id;
  final String peerName;
  final String peerPhone;
  final String? avatarAsset;
  final String? avatarUrl;
  final bool isOnline;
  final String? orderCode;
  final String? orderTitle;
  final String? orderStatusLabel;
  final ChatCategory category;
  final String lastMessagePreview;
  final bool lastMessageIsImage;
  final bool lastMessageDeliveredByMe;
  final String timeLabel;
  final int unreadCount;
  final bool archived;
  final List<ChatMessageItem> messages;

  String get initials {
    final parts = peerName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  ChatThread copyWith({
    String? lastMessagePreview,
    bool? lastMessageIsImage,
    bool? lastMessageDeliveredByMe,
    String? timeLabel,
    int? unreadCount,
    bool? archived,
    List<ChatMessageItem>? messages,
  }) {
    return ChatThread(
      id: id,
      peerName: peerName,
      peerPhone: peerPhone,
      avatarAsset: avatarAsset,
      avatarUrl: avatarUrl,
      isOnline: isOnline,
      orderCode: orderCode,
      orderTitle: orderTitle,
      orderStatusLabel: orderStatusLabel,
      category: category,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      lastMessageIsImage: lastMessageIsImage ?? this.lastMessageIsImage,
      lastMessageDeliveredByMe: lastMessageDeliveredByMe ?? this.lastMessageDeliveredByMe,
      timeLabel: timeLabel ?? this.timeLabel,
      unreadCount: unreadCount ?? this.unreadCount,
      archived: archived ?? this.archived,
      messages: messages ?? this.messages,
    );
  }
}
