package uz.ishchi.app.chat.dto;

import uz.ishchi.app.chat.ChatMessageType;

public record SendMessageRequest(
        ChatMessageType type,
        String text,
        String locationAddress,
        Double latitude,
        Double longitude,
        Long replyToId
) {}
