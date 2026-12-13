package uz.ishchi.app.chat.dto;

import java.time.Instant;
import java.util.List;

public record ChatPeerProfileDto(
        Long userId,
        String fullName,
        String username,
        String phone,
        String avatarUrl,
        String role,
        String regionName,
        String districtName,
        String about,
        Integer experienceYears,
        boolean verified,
        Double ratingAverage,
        Integer ratingCount,
        List<String> professions,
        Long workerProfileId,
        boolean online,
        Instant lastSeenAt
) {}
