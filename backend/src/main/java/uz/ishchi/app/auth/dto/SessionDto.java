package uz.ishchi.app.auth.dto;

import java.time.Instant;

public record SessionDto(
        Long id,
        String deviceName,
        String platform,
        String ipAddress,
        Instant createdAt,
        Instant lastUsedAt,
        Instant expiresAt,
        boolean current
) {}
