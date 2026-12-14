package uz.ishchi.app.kyc.dto;

import uz.ishchi.app.common.Role;
import uz.ishchi.app.kyc.KycDocumentType;
import uz.ishchi.app.kyc.KycStatus;

import java.time.Instant;

public record AdminKycSubmissionResponse(
        Long id,
        Long userId,
        String phone,
        String username,
        Role role,
        String fullName,
        String avatarUrl,
        String regionName,
        String districtName,
        KycDocumentType documentType,
        String documentNumber,
        KycStatus status,
        String rejectionReason,
        String adminNotes,
        Instant submittedAt,
        Instant reviewedAt,
        boolean hasPassportFront,
        boolean hasPassportBack,
        boolean hasSelfie,
        boolean accountVerified
) {
}
