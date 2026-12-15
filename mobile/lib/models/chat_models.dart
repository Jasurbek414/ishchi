enum ChatCategory {
  orders,
  services;

  static ChatCategory fromApi(String? raw) {
    return raw?.toUpperCase() == 'ORDERS' ? ChatCategory.orders : ChatCategory.services;
  }

  String get apiValue => this == ChatCategory.orders ? 'ORDERS' : 'SERVICES';
}

enum ChatMessageType {
  text,
  image,
  location;

  static ChatMessageType fromApi(String? raw) {
    return switch (raw?.toUpperCase()) {
      'IMAGE' => ChatMessageType.image,
      'LOCATION' => ChatMessageType.location,
      _ => ChatMessageType.text,
    };
  }

  String get apiValue => switch (this) {
        ChatMessageType.image => 'IMAGE',
        ChatMessageType.location => 'LOCATION',
        ChatMessageType.text => 'TEXT',
      };
}

class ChatMessageItem {
  const ChatMessageItem({
    required this.id,
    required this.threadId,
    required this.senderId,
    required this.isMe,
    required this.type,
    required this.createdAt,
    this.text,
    this.mediaUrl,
    this.locationAddress,
    this.latitude,
    this.longitude,
    this.isRead = false,
    this.edited = false,
    this.deleted = false,
    this.replyToId,
    this.replyToSenderName,
    this.replyToPreview,
  });

  final int id;
  final int threadId;
  final int senderId;
  final bool isMe;
  final ChatMessageType type;
  final DateTime createdAt;
  final String? text;
  final String? mediaUrl;
  final String? locationAddress;
  final double? latitude;
  final double? longitude;
  final bool isRead;
  final bool edited;
  final bool deleted;
  final int? replyToId;
  final String? replyToSenderName;
  final String? replyToPreview;

  String get timeLabel {
    final local = createdAt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  ChatMessageItem copyWith({
    bool? isMe,
    String? text,
    bool? isRead,
    bool? edited,
    bool? deleted,
  }) {
    return ChatMessageItem(
      id: id,
      threadId: threadId,
      senderId: senderId,
      isMe: isMe ?? this.isMe,
      type: type,
      createdAt: createdAt,
      text: text ?? this.text,
      mediaUrl: deleted == true ? null : mediaUrl,
      locationAddress: deleted == true ? null : locationAddress,
      latitude: deleted == true ? null : latitude,
      longitude: deleted == true ? null : longitude,
      isRead: isRead ?? this.isRead,
      edited: edited ?? this.edited,
      deleted: deleted ?? this.deleted,
      replyToId: replyToId,
      replyToSenderName: replyToSenderName,
      replyToPreview: replyToPreview,
    );
  }

  factory ChatMessageItem.fromJson(Map<String, dynamic> json) {
    return ChatMessageItem(
      id: (json['id'] as num).toInt(),
      threadId: (json['threadId'] as num).toInt(),
      senderId: (json['senderId'] as num).toInt(),
      isMe: json['isMe'] == true,
      type: ChatMessageType.fromApi(json['type']?.toString()),
      text: json['text']?.toString(),
      mediaUrl: json['mediaUrl']?.toString(),
      locationAddress: json['locationAddress']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      isRead: json['isRead'] == true,
      edited: json['edited'] == true,
      deleted: json['deleted'] == true,
      replyToId: (json['replyToId'] as num?)?.toInt(),
      replyToSenderName: json['replyToSenderName']?.toString(),
      replyToPreview: json['replyToPreview']?.toString(),
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'threadId': threadId,
        'senderId': senderId,
        'isMe': isMe,
        'type': type.apiValue,
        if (text != null) 'text': text,
        if (mediaUrl != null) 'mediaUrl': mediaUrl,
        if (locationAddress != null) 'locationAddress': locationAddress,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'isRead': isRead,
        'edited': edited,
        'deleted': deleted,
        if (replyToId != null) 'replyToId': replyToId,
        if (replyToSenderName != null) 'replyToSenderName': replyToSenderName,
        if (replyToPreview != null) 'replyToPreview': replyToPreview,
        'createdAt': createdAt.toIso8601String(),
      };
}

class ChatThread {
  const ChatThread({
    required this.id,
    required this.peerUserId,
    required this.peerName,
    this.peerUsername,
    required this.peerPhone,
    this.peerAvatarUrl,
    this.peerRole,
    this.isOnline = false,
    this.peerLastSeenAt,
    this.peerTyping = false,
    this.jobId,
    this.orderCode,
    this.orderTitle,
    this.orderStatusLabel,
    required this.category,
    required this.lastMessagePreview,
    required this.lastMessageType,
    this.lastMessageFromMe = false,
    this.lastMessageRead = false,
    required this.lastMessageAt,
    this.unreadCount = 0,
    this.archived = false,
  });

  final int id;
  final int peerUserId;
  final String peerName;
  final String? peerUsername;
  final String peerPhone;
  final String? peerAvatarUrl;
  final String? peerRole;
  final bool isOnline;
  final DateTime? peerLastSeenAt;
  final bool peerTyping;
  final int? jobId;
  final String? orderCode;
  final String? orderTitle;
  final String? orderStatusLabel;
  final ChatCategory category;
  final String lastMessagePreview;
  final ChatMessageType lastMessageType;
  final bool lastMessageFromMe;
  final bool lastMessageRead;
  final DateTime lastMessageAt;
  final int unreadCount;
  final bool archived;

  bool get lastMessageIsImage => lastMessageType == ChatMessageType.image;
  bool get lastMessageIsLocation => lastMessageType == ChatMessageType.location;

  String get timeLabel {
    final local = lastMessageAt.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(local.year, local.month, local.day);
    final diff = today.difference(msgDay).inDays;
    if (diff == 0) {
      return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
    if (diff == 1) return 'Kecha';
    const months = ['yan', 'fev', 'mar', 'apr', 'may', 'iyn', 'iyl', 'avg', 'sen', 'okt', 'noy', 'dek'];
    return '${local.day} ${months[local.month - 1]}';
  }

  String get lastSeenText {
    if (isOnline) return 'Onlayn';
    if (peerLastSeenAt == null) return 'Oxirgi marta yaqinda';
    final local = peerLastSeenAt!.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes.clamp(1, 59)} daqiqa oldin';
    }
    if (diff.inHours < 24 && DateTime.now().day == local.day) {
      return 'Bugun ${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    }
    return 'Oxirgi marta ${local.day}.${local.month.toString().padLeft(2, '0')}';
  }

  ChatThread copyWith({
    bool? isOnline,
    DateTime? peerLastSeenAt,
    bool? peerTyping,
    int? unreadCount,
    bool? archived,
    String? lastMessagePreview,
    ChatMessageType? lastMessageType,
    bool? lastMessageFromMe,
    bool? lastMessageRead,
    DateTime? lastMessageAt,
  }) {
    return ChatThread(
      id: id,
      peerUserId: peerUserId,
      peerName: peerName,
      peerUsername: peerUsername,
      peerPhone: peerPhone,
      peerAvatarUrl: peerAvatarUrl,
      peerRole: peerRole,
      isOnline: isOnline ?? this.isOnline,
      peerLastSeenAt: peerLastSeenAt ?? this.peerLastSeenAt,
      peerTyping: peerTyping ?? this.peerTyping,
      jobId: jobId,
      orderCode: orderCode,
      orderTitle: orderTitle,
      orderStatusLabel: orderStatusLabel,
      category: category,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      lastMessageType: lastMessageType ?? this.lastMessageType,
      lastMessageFromMe: lastMessageFromMe ?? this.lastMessageFromMe,
      lastMessageRead: lastMessageRead ?? this.lastMessageRead,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      unreadCount: unreadCount ?? this.unreadCount,
      archived: archived ?? this.archived,
    );
  }

  factory ChatThread.fromJson(Map<String, dynamic> json) {
    return ChatThread(
      id: (json['id'] as num).toInt(),
      peerUserId: (json['peerUserId'] as num).toInt(),
      peerName: json['peerName']?.toString() ?? 'Foydalanuvchi',
      peerUsername: json['peerUsername']?.toString(),
      peerPhone: json['peerPhone']?.toString() ?? '',
      peerAvatarUrl: json['peerAvatarUrl']?.toString(),
      peerRole: json['peerRole']?.toString(),
      isOnline: json['peerOnline'] == true,
      peerLastSeenAt: json['peerLastSeenAt'] != null
          ? DateTime.tryParse(json['peerLastSeenAt'].toString())
          : null,
      peerTyping: json['peerTyping'] == true,
      jobId: (json['jobId'] as num?)?.toInt(),
      orderCode: json['orderCode']?.toString(),
      orderTitle: json['orderTitle']?.toString(),
      orderStatusLabel: json['orderStatusLabel']?.toString(),
      category: ChatCategory.fromApi(json['category']?.toString()),
      lastMessagePreview: json['lastMessagePreview']?.toString() ?? '',
      lastMessageType: ChatMessageType.fromApi(json['lastMessageType']?.toString()),
      lastMessageFromMe: json['lastMessageFromMe'] == true,
      lastMessageRead: json['lastMessageRead'] == true,
      lastMessageAt: json['lastMessageAt'] != null
          ? DateTime.tryParse(json['lastMessageAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      archived: json['archived'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'peerUserId': peerUserId,
        'peerName': peerName,
        if (peerUsername != null) 'peerUsername': peerUsername,
        'peerPhone': peerPhone,
        if (peerAvatarUrl != null) 'peerAvatarUrl': peerAvatarUrl,
        if (peerRole != null) 'peerRole': peerRole,
        'peerOnline': isOnline,
        if (peerLastSeenAt != null) 'peerLastSeenAt': peerLastSeenAt!.toIso8601String(),
        'peerTyping': peerTyping,
        if (jobId != null) 'jobId': jobId,
        if (orderCode != null) 'orderCode': orderCode,
        if (orderTitle != null) 'orderTitle': orderTitle,
        if (orderStatusLabel != null) 'orderStatusLabel': orderStatusLabel,
        'category': category.apiValue,
        'lastMessagePreview': lastMessagePreview,
        'lastMessageType': lastMessageType.apiValue,
        'lastMessageFromMe': lastMessageFromMe,
        'lastMessageRead': lastMessageRead,
        'lastMessageAt': lastMessageAt.toIso8601String(),
        'unreadCount': unreadCount,
        'archived': archived,
      };
}

class ChatContact {
  const ChatContact({
    required this.userId,
    required this.fullName,
    this.username,
    required this.phone,
    this.avatarUrl,
    required this.role,
    this.subtitle,
    this.online = false,
    this.workerProfileId,
  });

  final int userId;
  final String fullName;
  final String? username;
  final String phone;
  final String? avatarUrl;
  final String role;
  final String? subtitle;
  final bool online;
  final int? workerProfileId;

  factory ChatContact.fromJson(Map<String, dynamic> json) {
    return ChatContact(
      userId: (json['userId'] as num).toInt(),
      fullName: json['fullName']?.toString() ?? '',
      username: json['username']?.toString(),
      phone: json['phone']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString(),
      role: json['role']?.toString() ?? '',
      subtitle: json['subtitle']?.toString(),
      online: json['online'] == true,
      workerProfileId: (json['workerProfileId'] as num?)?.toInt(),
    );
  }
}

class ChatPeerProfile {
  const ChatPeerProfile({
    required this.userId,
    required this.fullName,
    this.username,
    required this.phone,
    this.avatarUrl,
    required this.role,
    this.regionName,
    this.districtName,
    this.about,
    this.experienceYears,
    this.verified = false,
    this.ratingAverage,
    this.ratingCount = 0,
    this.professions = const [],
    this.workerProfileId,
    this.online = false,
  });

  final int userId;
  final String fullName;
  final String? username;
  final String phone;
  final String? avatarUrl;
  final String role;
  final String? regionName;
  final String? districtName;
  final String? about;
  final int? experienceYears;
  final bool verified;
  final double? ratingAverage;
  final int ratingCount;
  final List<String> professions;
  final int? workerProfileId;
  final bool online;

  factory ChatPeerProfile.fromJson(Map<String, dynamic> json) {
    return ChatPeerProfile(
      userId: (json['userId'] as num).toInt(),
      fullName: json['fullName']?.toString() ?? '',
      username: json['username']?.toString(),
      phone: json['phone']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString(),
      role: json['role']?.toString() ?? '',
      regionName: json['regionName']?.toString(),
      districtName: json['districtName']?.toString(),
      about: json['about']?.toString(),
      experienceYears: (json['experienceYears'] as num?)?.toInt(),
      verified: json['verified'] == true,
      ratingAverage: (json['ratingAverage'] as num?)?.toDouble(),
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      professions: (json['professions'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      workerProfileId: (json['workerProfileId'] as num?)?.toInt(),
      online: json['online'] == true,
    );
  }
}
