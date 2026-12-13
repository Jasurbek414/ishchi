package uz.ishchi.app.chat;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.test.util.ReflectionTestUtils;
import uz.ishchi.app.chat.ws.ChatPresenceService;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.location.DistrictRepository;
import uz.ishchi.app.location.RegionRepository;
import uz.ishchi.app.notification.NotificationService;
import uz.ishchi.app.profession.ProfessionRepository;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.ProfileService;
import uz.ishchi.app.profile.WorkExperienceRepository;
import uz.ishchi.app.profile.WorkerProfile;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.profile.dto.ProfileUpdateRequest;
import uz.ishchi.app.user.RefreshTokenRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.WalletService;

import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class ChatUsernameContactsTest {

    @Mock private ChatThreadRepository threadRepository;
    @Mock private ChatMessageRepository messageRepository;
    @Mock private UserRepository userRepository;
    @Mock private WorkerProfileRepository workerProfileRepository;
    @Mock private EmployerProfileRepository employerProfileRepository;
    @Mock private JobRepository jobRepository;
    @Mock private FileStorageService fileStorageService;
    @Mock private NotificationService notificationService;
    @Mock private WalletService walletService;
    @Mock private ChatPresenceService chatPresenceService;

    @Mock private WorkExperienceRepository workExperienceRepository;
    @Mock private RegionRepository regionRepository;
    @Mock private DistrictRepository districtRepository;
    @Mock private ProfessionRepository professionRepository;
    @Mock private RefreshTokenRepository refreshTokenRepository;

    private ChatService chatService;
    private ProfileService profileService;
    private User me;
    private User other;

    @BeforeEach
    void setUp() {
        chatService = new ChatService(
                threadRepository, messageRepository, userRepository,
                workerProfileRepository, employerProfileRepository,
                jobRepository, fileStorageService, notificationService, walletService, chatPresenceService);

        profileService = new ProfileService(
                workerProfileRepository, employerProfileRepository, workExperienceRepository,
                regionRepository, districtRepository, professionRepository,
                fileStorageService, userRepository, refreshTokenRepository);

        me = new User("+998901112233", "h", Role.WORKER);
        ReflectionTestUtils.setField(me, "id", 1L);
        me.setVerified(true);

        other = new User("+998909998877", "h", Role.EMPLOYER);
        ReflectionTestUtils.setField(other, "id", 2L);
        other.setVerified(true);
        other.setUsername("behzod_usta");
    }

    @Test
    void usernameValidationRejectsReservedAndAllowsCleanTelegramHandle() {
        var reserved = profileService.checkUsernameAvailability(me, "@admin");
        assertThat(reserved.available()).isFalse();

        when(userRepository.existsByUsernameIgnoreCaseAndIdNot("jasur_97", 1L)).thenReturn(false);
        var ok = profileService.checkUsernameAvailability(me, " @Jasur_97 ");
        assertThat(ok.available()).isTrue();
        assertThat(ok.username()).isEqualTo("jasur_97");

        EmployerProfile ep = new EmployerProfile();
        ep.setUser(other);
        ep.setFirstName("Behzod");
        ep.setLastName("Nazarov");
        when(userRepository.findById(1L)).thenReturn(Optional.of(me));
        when(userRepository.existsByUsernameIgnoreCaseAndIdNot("behzod_usta", 1L)).thenReturn(true);

        assertThatThrownBy(() -> profileService.updateProfile(me, new ProfileUpdateRequest(
                null, null, "behzod_usta", null, null, null, null, null, null, null,
                null, null, null, null, null, null, null)))
                .isInstanceOf(ApiException.class);
    }

    @Test
    void searchContactsFindsByNickWithOrWithoutAtAndByPhoneDigits() {
        EmployerProfile ep = new EmployerProfile();
        ep.setUser(other);
        ep.setFirstName("Behzod");
        ep.setLastName("Nazarov");

        when(userRepository.findAll()).thenReturn(List.of(me, other));
        when(workerProfileRepository.findByUserIdIn(any())).thenReturn(List.of());
        when(employerProfileRepository.findByUserIdIn(any())).thenReturn(List.of(ep));

        var byNick = chatService.searchContacts(me, "@behzod_usta");
        assertThat(byNick).hasSize(1);
        assertThat(byNick.get(0).username()).isEqualTo("behzod_usta");

        var byPhone = chatService.searchContacts(me, "90 999-88-77");
        assertThat(byPhone).hasSize(1);
        assertThat(byPhone.get(0).userId()).isEqualTo(2L);
    }

    @Test
    void matchContactsNormalizesDevicePhoneBookNumbers() {
        WorkerProfile wp = new WorkerProfile();
        ReflectionTestUtils.setField(wp, "id", 55L);
        wp.setUser(other);
        wp.setFirstName("Behzod");
        wp.setLastName("Nazarov");
        ReflectionTestUtils.setField(other, "role", Role.WORKER);

        when(userRepository.findByPhoneInAndActiveTrue(any())).thenReturn(List.of(me, other));
        when(workerProfileRepository.findByUserIdIn(any())).thenReturn(List.of(wp));
        when(employerProfileRepository.findByUserIdIn(any())).thenReturn(List.of());

        var matched = chatService.matchContacts(me, List.of("90 999 88 77", "998901112233", "invalid"));
        assertThat(matched).hasSize(1);
        assertThat(matched.get(0).userId()).isEqualTo(2L);
        assertThat(matched.get(0).workerProfileId()).isEqualTo(55L);
    }
}
