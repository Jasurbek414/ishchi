package uz.ishchi.app.kyc;

import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.kyc.dto.AdminKycSubmissionResponse;
import uz.ishchi.app.kyc.dto.KycStatsResponse;
import uz.ishchi.app.kyc.dto.KycSubmissionResponse;
import uz.ishchi.app.notification.NotificationService;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.WorkerProfile;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.settings.AppSettings;
import uz.ishchi.app.settings.AppSettingsService;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.WalletService;

import java.time.Instant;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class KycService {

    private final KycVerificationRepository kycRepository;
    private final WorkerProfileRepository workerProfileRepository;
    private final EmployerProfileRepository employerProfileRepository;
    private final UserRepository userRepository;
    private final FileStorageService fileStorageService;
    private final WalletService walletService;
    private final NotificationService notificationService;
    private final AppSettingsService appSettingsService;

    @Transactional(readOnly = true)
    public KycSubmissionResponse getMyStatus(User user) {
        User managed = userRepository.findById(user.getId())
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        AppSettings settings = appSettingsService.getRaw();
        WorkerProfile wp = workerProfileRepository.findByUserId(managed.getId()).orElse(null);
        EmployerProfile ep = employerProfileRepository.findByUserId(managed.getId()).orElse(null);

        boolean profileVerified = (wp != null && wp.isVerified()) || (ep != null && ep.isVerified());
        String defaultFullName = resolveFullName(managed, wp, ep);

        KycVerification kyc = kycRepository.findByUserId(managed.getId()).orElse(null);
        if (kyc == null) {
            return new KycSubmissionResponse(
                    null,
                    profileVerified ? KycStatus.APPROVED : null,
                    KycDocumentType.ID_CARD,
                    null,
                    defaultFullName,
                    managed.getRole(),
                    false,
                    false,
                    false,
                    null,
                    null,
                    null,
                    profileVerified,
                    settings.getVerificationBonusStars(),
                    settings.isStarsEnabled()
            );
        }

        return new KycSubmissionResponse(
                kyc.getId(),
                kyc.getStatus(),
                kyc.getDocumentType(),
                kyc.getDocumentNumber(),
                kyc.getFullName(),
                kyc.getRole(),
                kyc.getPassportFrontPath() != null && !kyc.getPassportFrontPath().isBlank(),
                kyc.getPassportBackPath() != null && !kyc.getPassportBackPath().isBlank(),
                kyc.getSelfiePath() != null && !kyc.getSelfiePath().isBlank(),
                kyc.getRejectionReason(),
                kyc.getSubmittedAt(),
                kyc.getReviewedAt(),
                profileVerified,
                settings.getVerificationBonusStars(),
                settings.isStarsEnabled()
        );
    }

    @Transactional
    public KycSubmissionResponse submit(
            User user,
            KycDocumentType documentType,
            String documentNumber,
            String fullNameOverride,
            MultipartFile passportFront,
            MultipartFile passportBack,
            MultipartFile selfie
    ) {
        User managed = userRepository.findById(user.getId())
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        if (managed.getRole() == Role.ADMIN) {
            throw ApiException.badRequest("Administrator uchun KYC arizasi talab qilinmaydi");
        }

        KycVerification existing = kycRepository.findByUserId(managed.getId()).orElse(null);
        if (existing != null && existing.getStatus() == KycStatus.APPROVED) {
            throw ApiException.conflict("Sizning shaxsingiz allaqachon tasdiqlangan");
        }

        if (passportFront == null || passportFront.isEmpty()) {
            throw ApiException.badRequest("Pasport yoki ID karta old tomoni rasmini yuklang");
        }
        if (selfie == null || selfie.isEmpty()) {
            throw ApiException.badRequest("Hujjat bilan tushilgan selfie rasmini yuklang");
        }

        WorkerProfile wp = workerProfileRepository.findByUserId(managed.getId()).orElse(null);
        EmployerProfile ep = employerProfileRepository.findByUserId(managed.getId()).orElse(null);
        String resolvedName = (fullNameOverride != null && !fullNameOverride.isBlank())
                ? fullNameOverride.trim()
                : resolveFullName(managed, wp, ep);
        if (resolvedName.length() > 200) {
            resolvedName = resolvedName.substring(0, 200);
        }

        String normalizedDocNumber = documentNumber != null && !documentNumber.isBlank()
                ? documentNumber.trim().toUpperCase().replaceAll("\\s+", " ")
                : null;
        if (normalizedDocNumber != null && normalizedDocNumber.length() > 40) {
            throw ApiException.badRequest("Hujjat raqami 40 belgidan oshmasligi kerak");
        }

        String oldFront = existing != null ? existing.getPassportFrontPath() : null;
        String oldBack = existing != null ? existing.getPassportBackPath() : null;
        String oldSelfie = existing != null ? existing.getSelfiePath() : null;

        String frontPath = fileStorageService.storePrivateKycDocument(passportFront);
        String backPath = (passportBack != null && !passportBack.isEmpty())
                ? fileStorageService.storePrivateKycDocument(passportBack)
                : null;
        String selfiePath = fileStorageService.storePrivateKycDocument(selfie);

        KycVerification kyc = existing != null ? existing : new KycVerification();
        kyc.setUser(managed);
        kyc.setRole(managed.getRole());
        kyc.setFullName(resolvedName);
        kyc.setDocumentType(documentType != null ? documentType : KycDocumentType.ID_CARD);
        kyc.setDocumentNumber(normalizedDocNumber);
        kyc.setPassportFrontPath(frontPath);
        kyc.setPassportBackPath(backPath);
        kyc.setSelfiePath(selfiePath);
        kyc.setStatus(KycStatus.PENDING);
        kyc.setRejectionReason(null);
        kyc.setReviewedAt(null);
        kyc.setReviewedBy(null);
        kyc.setSubmittedAt(Instant.now());
        kyc.setUpdatedAt(Instant.now());

        kycRepository.save(kyc);

        fileStorageService.deletePrivateFileAfterCommit(oldFront);
        fileStorageService.deletePrivateFileAfterCommit(oldBack);
        fileStorageService.deletePrivateFileAfterCommit(oldSelfie);

        return getMyStatus(managed);
    }

    @Transactional(readOnly = true)
    public FileStorageService.StoredPrivateFile loadOwnerDocument(User user, String slot) {
        KycVerification kyc = kycRepository.findByUserId(user.getId())
                .orElseThrow(() -> ApiException.notFound("KYC arizasi topilmadi"));
        return loadSlotFile(kyc, slot);
    }

    @Transactional(readOnly = true)
    public FileStorageService.StoredPrivateFile loadAdminDocument(Long submissionId, String slot) {
        KycVerification kyc = kycRepository.findById(submissionId)
                .orElseThrow(() -> ApiException.notFound("KYC arizasi topilmadi"));
        return loadSlotFile(kyc, slot);
    }

    private FileStorageService.StoredPrivateFile loadSlotFile(KycVerification kyc, String slot) {
        String path = switch (slot == null ? "" : slot.trim().toLowerCase()) {
            case "front" -> kyc.getPassportFrontPath();
            case "back" -> kyc.getPassportBackPath();
            case "selfie" -> kyc.getSelfiePath();
            default -> throw ApiException.badRequest("Noto'g'ri hujjat turi");
        };
        if (path == null || path.isBlank()) {
            throw ApiException.notFound("Bu hujjat yuklanmagan");
        }
        return fileStorageService.loadPrivateKycDocument(path);
    }

    @Transactional(readOnly = true)
    public KycStatsResponse getAdminStats() {
        long pending = kycRepository.countByStatus(KycStatus.PENDING);
        long approved = kycRepository.countByStatus(KycStatus.APPROVED);
        long rejected = kycRepository.countByStatus(KycStatus.REJECTED);
        return new KycStatsResponse(pending, approved, rejected, pending + approved + rejected);
    }

    @Transactional(readOnly = true)
    public Page<AdminKycSubmissionResponse> listSubmissions(KycStatus status, String search, Pageable pageable) {
        String cleanSearch = search == null ? "" : search.trim();
        if (cleanSearch.startsWith("#")) {
            cleanSearch = cleanSearch.substring(1).trim();
        }
        Page<KycVerification> page = kycRepository.searchSubmissions(status, cleanSearch, pageable);
        List<Long> userIds = page.getContent().stream().map(k -> k.getUser().getId()).toList();
        Map<Long, WorkerProfile> workers = new HashMap<>();
        Map<Long, EmployerProfile> employers = new HashMap<>();
        if (!userIds.isEmpty()) {
            workerProfileRepository.findByUserIdIn(userIds).forEach(p -> workers.put(p.getUser().getId(), p));
            employerProfileRepository.findByUserIdIn(userIds).forEach(p -> employers.put(p.getUser().getId(), p));
        }

        return page.map(k -> toAdminResponse(k, workers.get(k.getUser().getId()), employers.get(k.getUser().getId())));
    }

    @Transactional
    public AdminKycSubmissionResponse approve(Long submissionId, User admin, String adminNotes) {
        KycVerification kyc = kycRepository.findById(submissionId)
                .orElseThrow(() -> ApiException.notFound("KYC arizasi topilmadi"));
        User user = kyc.getUser();
        Instant now = Instant.now();

        kyc.setStatus(KycStatus.APPROVED);
        kyc.setRejectionReason(null);
        kyc.setAdminNotes(adminNotes != null && !adminNotes.isBlank() ? adminNotes.trim() : null);
        kyc.setReviewedAt(now);
        kyc.setReviewedBy(admin.getId());
        kyc.setUpdatedAt(now);
        kycRepository.save(kyc);

        WorkerProfile wp = workerProfileRepository.findByUserId(user.getId()).orElse(null);
        if (wp != null) {
            wp.setVerified(true);
            wp.setVerifiedAt(now);
            workerProfileRepository.save(wp);
        }
        EmployerProfile ep = employerProfileRepository.findByUserId(user.getId()).orElse(null);
        if (ep != null) {
            ep.setVerified(true);
            ep.setVerifiedAt(now);
            employerProfileRepository.save(ep);
        }

        walletService.awardVerificationBonus(user);
        notificationService.sendToUser(
                user,
                "Shaxsingiz tasdiqlandi!",
                "Tabriklaymiz! Shaxsni tasdiqlash (KYC) arizangiz ma'qullandi va profilingizga rasmiy tasdiq belgisi berildi.",
                "kyc_approved",
                Map.of("type", "kyc_approved", "submissionId", String.valueOf(kyc.getId()))
        );

        return toAdminResponse(kyc, wp, ep);
    }

    @Transactional
    public AdminKycSubmissionResponse reject(Long submissionId, User admin, String reason, String adminNotes) {
        KycVerification kyc = kycRepository.findById(submissionId)
                .orElseThrow(() -> ApiException.notFound("KYC arizasi topilmadi"));
        User user = kyc.getUser();
        Instant now = Instant.now();

        String cleanReason = (reason != null && !reason.isBlank())
                ? reason.trim()
                : "Yuklangan hujjat yoki selfie talablarga mos kelmadi. Iltimos, aniqroq rasm yuklang.";

        kyc.setStatus(KycStatus.REJECTED);
        kyc.setRejectionReason(cleanReason);
        if (adminNotes != null && !adminNotes.isBlank()) {
            kyc.setAdminNotes(adminNotes.trim());
        }
        kyc.setReviewedAt(now);
        kyc.setReviewedBy(admin.getId());
        kyc.setUpdatedAt(now);
        kycRepository.save(kyc);

        WorkerProfile wp = workerProfileRepository.findByUserId(user.getId()).orElse(null);
        if (wp != null && wp.isVerified()) {
            wp.setVerified(false);
            wp.setVerifiedAt(null);
            workerProfileRepository.save(wp);
        }
        EmployerProfile ep = employerProfileRepository.findByUserId(user.getId()).orElse(null);
        if (ep != null && ep.isVerified()) {
            ep.setVerified(false);
            ep.setVerifiedAt(null);
            employerProfileRepository.save(ep);
        }

        notificationService.sendToUser(
                user,
                "Identifikatsiya rad etildi",
                cleanReason,
                "kyc_rejected",
                Map.of("type", "kyc_rejected", "submissionId", String.valueOf(kyc.getId()))
        );

        return toAdminResponse(kyc, wp, ep);
    }

    private String resolveFullName(User user, WorkerProfile wp, EmployerProfile ep) {
        if (user.getRole() == Role.WORKER && wp != null) {
            return (wp.getFirstName() + " " + wp.getLastName()).trim();
        }
        if (ep != null) {
            return ep.getFullName();
        }
        if (wp != null) {
            return (wp.getFirstName() + " " + wp.getLastName()).trim();
        }
        return user.getPhone();
    }

    private AdminKycSubmissionResponse toAdminResponse(KycVerification k, WorkerProfile wp, EmployerProfile ep) {
        User u = k.getUser();
        String avatarUrl = null;
        String regionName = null;
        String districtName = null;
        if (k.getRole() == Role.WORKER && wp != null) {
            avatarUrl = wp.getAvatarUrl();
            regionName = wp.getRegion() != null ? wp.getRegion().getName() : null;
            districtName = wp.getDistrict() != null ? wp.getDistrict().getName() : null;
        } else if (ep != null) {
            avatarUrl = ep.getAvatarUrl();
            regionName = ep.getRegion() != null ? ep.getRegion().getName() : null;
            districtName = ep.getDistrict() != null ? ep.getDistrict().getName() : null;
        } else if (wp != null) {
            avatarUrl = wp.getAvatarUrl();
            regionName = wp.getRegion() != null ? wp.getRegion().getName() : null;
            districtName = wp.getDistrict() != null ? wp.getDistrict().getName() : null;
        }
        boolean verified = (wp != null && wp.isVerified()) || (ep != null && ep.isVerified());

        return new AdminKycSubmissionResponse(
                k.getId(),
                u.getId(),
                u.getPhone(),
                u.getUsername(),
                k.getRole(),
                k.getFullName(),
                avatarUrl,
                regionName,
                districtName,
                k.getDocumentType(),
                k.getDocumentNumber(),
                k.getStatus(),
                k.getRejectionReason(),
                k.getAdminNotes(),
                k.getSubmittedAt(),
                k.getReviewedAt(),
                k.getPassportFrontPath() != null && !k.getPassportFrontPath().isBlank(),
                k.getPassportBackPath() != null && !k.getPassportBackPath().isBlank(),
                k.getSelfiePath() != null && !k.getSelfiePath().isBlank(),
                verified
        );
    }
}
