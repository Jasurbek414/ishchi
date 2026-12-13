package uz.ishchi.app.chat.dto;

import java.time.Instant;

public record ChatContactDto(
        Long userId,
        String fullName,
        String username,
        String phone,
        String avatarUrl,
        String role,
        String subtitle,
        boolean online,
        Instant lastSeenAt,
        Long workerProfileId
) {}
