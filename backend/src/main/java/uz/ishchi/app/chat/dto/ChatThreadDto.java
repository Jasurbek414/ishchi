package uz.ishchi.app.chat.dto;

import uz.ishchi.app.chat.ChatMessageType;

import java.time.Instant;

public record ChatThreadDto(
        Long id,
        Long peerUserId,
        String peerName,
        String peerUsername,
        String peerPhone,
        String peerAvatarUrl,
        String peerRole,
        boolean peerOnline,
        Instant peerLastSeenAt,
        boolean peerTyping,
        Long jobId,
        String orderCode,
        String orderTitle,
        String orderStatusLabel,
        String category,
        boolean archived,
        long unreadCount,
        String lastMessagePreview,
        ChatMessageType lastMessageType,
        boolean lastMessageFromMe,
        boolean lastMessageRead,
        Instant lastMessageAt
) {}
