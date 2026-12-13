package uz.ishchi.app.chat.dto;

import uz.ishchi.app.chat.ChatMessageType;

import java.time.Instant;

public record ChatMessageDto(
        Long id,
        Long threadId,
        Long senderId,
        boolean isMe,
        ChatMessageType type,
        String text,
        String mediaUrl,
        String locationAddress,
        Double latitude,
        Double longitude,
        boolean isRead,
        boolean edited,
        boolean deleted,
        Long replyToId,
        String replyToSenderName,
        String replyToPreview,
        Instant createdAt
) {}
