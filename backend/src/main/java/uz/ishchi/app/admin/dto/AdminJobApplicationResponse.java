package uz.ishchi.app.admin.dto;

import uz.ishchi.app.common.ApplicationStatus;

import java.time.Instant;

public record AdminJobApplicationResponse(
        Long applicationId,
        Long workerUserId,
        String workerName,
        String workerPhone,
        String workerAvatarUrl,
        String regionName,
        Double ratingAverage,
        Integer ratingCount,
        boolean verified,
        ApplicationStatus status,
        Instant createdAt
) {
}
