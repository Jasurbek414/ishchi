package uz.ishchi.app.kyc.dto;

import uz.ishchi.app.common.Role;
import uz.ishchi.app.kyc.KycDocumentType;
import uz.ishchi.app.kyc.KycStatus;

import java.time.Instant;

public record KycSubmissionResponse(
        Long id,
        KycStatus status,
        KycDocumentType documentType,
        String documentNumber,
        String fullName,
        Role role,
        boolean hasPassportFront,
        boolean hasPassportBack,
        boolean hasSelfie,
        String rejectionReason,
        Instant submittedAt,
        Instant reviewedAt,
        boolean verified,
        long verificationBonusStars,
        boolean starsEnabled
) {
}
