package uz.ishchi.app.kyc;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.util.ReflectionTestUtils;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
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

import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class KycServiceTest {

    @Mock private KycVerificationRepository kycRepository;
    @Mock private WorkerProfileRepository workerProfileRepository;
    @Mock private EmployerProfileRepository employerProfileRepository;
    @Mock private UserRepository userRepository;
    @Mock private FileStorageService fileStorageService;
    @Mock private WalletService walletService;
    @Mock private NotificationService notificationService;
    @Mock private AppSettingsService appSettingsService;

    private KycService kycService;
    private User employer;
    private User admin;
    private EmployerProfile employerProfile;
    private WorkerProfile workerProfile;

    @BeforeEach
    void setUp() {
        kycService = new KycService(
                kycRepository,
                workerProfileRepository,
                employerProfileRepository,
                userRepository,
                fileStorageService,
                walletService,
                notificationService,
                appSettingsService
        );

        employer = new User("+998901234567", "hash", Role.EMPLOYER);
        ReflectionTestUtils.setField(employer, "id", 10L);

        admin = new User("+998900000001", "hash", Role.ADMIN);
        ReflectionTestUtils.setField(admin, "id", 1L);

        employerProfile = new EmployerProfile();
        employerProfile.setUser(employer);
        employerProfile.setFirstName("Jasur");
        employerProfile.setLastName("Karimov");

        workerProfile = new WorkerProfile();
        workerProfile.setUser(employer);
        workerProfile.setFirstName("Jasur");
        workerProfile.setLastName("Karimov");

        AppSettings settings = new AppSettings();
        settings.setStarsEnabled(true);
        settings.setVerificationBonusStars(50);

        when(userRepository.findById(10L)).thenReturn(Optional.of(employer));
        when(appSettingsService.getRaw()).thenReturn(settings);
        when(employerProfileRepository.findByUserId(10L)).thenReturn(Optional.of(employerProfile));
        when(workerProfileRepository.findByUserId(10L)).thenReturn(Optional.of(workerProfile));
    }

    @Test
    void employerCanSubmitPassportFrontBackAndSelfieForKyc() {
        MockMultipartFile front = new MockMultipartFile("passportFront", "front.jpg", "image/jpeg", new byte[]{1, 2, 3});
        MockMultipartFile back = new MockMultipartFile("passportBack", "back.jpg", "image/jpeg", new byte[]{4, 5, 6});
        MockMultipartFile selfie = new MockMultipartFile("selfie", "selfie.jpg", "image/jpeg", new byte[]{7, 8, 9});

        when(fileStorageService.storePrivateKycDocument(front)).thenReturn("kyc-private/front.jpg");
        when(fileStorageService.storePrivateKycDocument(back)).thenReturn("kyc-private/back.jpg");
        when(fileStorageService.storePrivateKycDocument(selfie)).thenReturn("kyc-private/selfie.jpg");

        KycVerification[] savedHolder = new KycVerification[1];
        when(kycRepository.findByUserId(10L)).thenAnswer(inv -> Optional.ofNullable(savedHolder[0]));
        when(kycRepository.save(any(KycVerification.class))).thenAnswer(inv -> {
            KycVerification k = inv.getArgument(0);
            ReflectionTestUtils.setField(k, "id", 99L);
            savedHolder[0] = k;
            return k;
        });

        KycSubmissionResponse res = kycService.submit(
                employer, KycDocumentType.ID_CARD, "ad 1234567", null, front, back, selfie);

        assertThat(res.status()).isEqualTo(KycStatus.PENDING);
        assertThat(res.documentNumber()).isEqualTo("AD 1234567");
        assertThat(res.fullName()).isEqualTo("Jasur Karimov");
        assertThat(res.hasPassportFront()).isTrue();
        assertThat(res.hasPassportBack()).isTrue();
        assertThat(res.hasSelfie()).isTrue();
        assertThat(res.verified()).isFalse();
        assertThat(res.verificationBonusStars()).isEqualTo(50);
    }

    @Test
    void rejectsMissingSelfie() {
        MockMultipartFile front = new MockMultipartFile("passportFront", "front.jpg", "image/jpeg", new byte[]{1, 2, 3});
        MockMultipartFile emptySelfie = new MockMultipartFile("selfie", new byte[0]);

        assertThatThrownBy(() -> kycService.submit(
                employer, KycDocumentType.PASSPORT, null, null, front, null, emptySelfie))
                .isInstanceOf(ApiException.class)
                .hasMessageContaining("selfie");
    }

    @Test
    void approvingKycVerifiesBothProfilesAndGrantsBonus() {
        KycVerification kyc = new KycVerification();
        ReflectionTestUtils.setField(kyc, "id", 55L);
        kyc.setUser(employer);
        kyc.setRole(Role.EMPLOYER);
        kyc.setFullName("Jasur Karimov");
        kyc.setPassportFrontPath("kyc-private/f.jpg");
        kyc.setSelfiePath("kyc-private/s.jpg");
        kyc.setStatus(KycStatus.PENDING);

        when(kycRepository.findById(55L)).thenReturn(Optional.of(kyc));
        when(kycRepository.save(any(KycVerification.class))).thenAnswer(inv -> inv.getArgument(0));

        var adminRes = kycService.approve(55L, admin, "Hammasi aniq");

        assertThat(adminRes.status()).isEqualTo(KycStatus.APPROVED);
        assertThat(adminRes.accountVerified()).isTrue();
        assertThat(employerProfile.isVerified()).isTrue();
        assertThat(workerProfile.isVerified()).isTrue();
        verify(walletService).awardVerificationBonus(employer);
        verify(notificationService).sendToUser(eq(employer), anyString(), anyString(), eq("kyc_approved"), anyMap());

        // Cannot resubmit once approved
        when(kycRepository.findByUserId(10L)).thenReturn(Optional.of(kyc));
        MockMultipartFile front = new MockMultipartFile("passportFront", "front.jpg", "image/jpeg", new byte[]{1, 2, 3});
        MockMultipartFile selfie = new MockMultipartFile("selfie", "selfie.jpg", "image/jpeg", new byte[]{7, 8, 9});
        assertThatThrownBy(() -> kycService.submit(
                employer, KycDocumentType.ID_CARD, null, null, front, null, selfie))
                .isInstanceOf(ApiException.class)
                .hasMessageContaining("allaqachon tasdiqlangan");
    }

    @Test
    void rejectingKycRevokesVerifiedAndDeletesOldFilesOnResubmit() {
        employerProfile.setVerified(true);
        KycVerification kyc = new KycVerification();
        ReflectionTestUtils.setField(kyc, "id", 77L);
        kyc.setUser(employer);
        kyc.setRole(Role.EMPLOYER);
        kyc.setFullName("Jasur Karimov");
        kyc.setPassportFrontPath("kyc-private/old-f.jpg");
        kyc.setSelfiePath("kyc-private/old-s.jpg");
        kyc.setStatus(KycStatus.PENDING);

        when(kycRepository.findById(77L)).thenReturn(Optional.of(kyc));
        when(kycRepository.findByUserId(10L)).thenReturn(Optional.of(kyc));
        when(kycRepository.save(any(KycVerification.class))).thenAnswer(inv -> inv.getArgument(0));

        var rejected = kycService.reject(77L, admin, "Selfie xira", null);

        assertThat(rejected.status()).isEqualTo(KycStatus.REJECTED);
        assertThat(employerProfile.isVerified()).isFalse();
        assertThat(rejected.rejectionReason()).isEqualTo("Selfie xira");

        MockMultipartFile newFront = new MockMultipartFile("passportFront", "f2.jpg", "image/jpeg", new byte[]{1, 2});
        MockMultipartFile newSelfie = new MockMultipartFile("selfie", "s2.jpg", "image/jpeg", new byte[]{3, 4});
        when(fileStorageService.storePrivateKycDocument(newFront)).thenReturn("kyc-private/new-f.jpg");
        when(fileStorageService.storePrivateKycDocument(newSelfie)).thenReturn("kyc-private/new-s.jpg");

        var resubmitted = kycService.submit(employer, KycDocumentType.ID_CARD, null, null, newFront, null, newSelfie);
        assertThat(resubmitted.status()).isEqualTo(KycStatus.PENDING);
        verify(fileStorageService).deletePrivateFileAfterCommit("kyc-private/old-f.jpg");
        verify(fileStorageService).deletePrivateFileAfterCommit("kyc-private/old-s.jpg");
    }
}
