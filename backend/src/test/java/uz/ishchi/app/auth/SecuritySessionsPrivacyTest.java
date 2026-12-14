package uz.ishchi.app.auth;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.web.socket.WebSocketSession;
import uz.ishchi.app.chat.ChatThreadRepository;
import uz.ishchi.app.chat.ws.ChatPresenceService;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.config.OtpProperties;
import uz.ishchi.app.location.District;
import uz.ishchi.app.location.DistrictRepository;
import uz.ishchi.app.location.Region;
import uz.ishchi.app.location.RegionRepository;
import uz.ishchi.app.profession.Profession;
import uz.ishchi.app.profession.ProfessionRepository;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.ProfileService;
import uz.ishchi.app.profile.WorkExperienceRepository;
import uz.ishchi.app.profile.WorkerProfile;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.profile.dto.ProfileUpdateRequest;
import uz.ishchi.app.profile.dto.UpdatePrivacyRequest;
import uz.ishchi.app.security.AuthThrottle;
import uz.ishchi.app.security.JwtService;
import uz.ishchi.app.security.TokenHasher;
import uz.ishchi.app.telegram.TelegramService;
import uz.ishchi.app.user.RefreshToken;
import uz.ishchi.app.user.RefreshTokenRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.WalletService;

import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class SecuritySessionsPrivacyTest {

    @Mock private UserRepository userRepository;
    @Mock private RefreshTokenRepository refreshTokenRepository;
    @Mock private OtpCodeRepository otpCodeRepository;
    @Mock private OtpService otpService;
    @Mock private JwtService jwtService;
    @Mock private RegionRepository regionRepository;
    @Mock private DistrictRepository districtRepository;
    @Mock private WorkerProfileRepository workerProfileRepository;
    @Mock private EmployerProfileRepository employerProfileRepository;
    @Mock private ProfessionRepository professionRepository;
    @Mock private WalletService walletService;
    @Mock private TelegramService telegramService;
    @Mock private OtpProperties otpProperties;
    @Mock private OtpAttemptTracker otpAttemptTracker;
    @Mock private AuthThrottle authThrottle;
    @Mock private WorkExperienceRepository workExperienceRepository;
    @Mock private FileStorageService fileStorageService;
    @Mock private ChatThreadRepository threadRepository;
    @Mock private WebSocketSession session;

    private final PasswordEncoder passwordEncoder = new BCryptPasswordEncoder();
    private AuthService authService;
    private ProfileService profileService;
    private ChatPresenceService presenceService;
    private User me;

    @BeforeEach
    void setUp() {
        authService = new AuthService(
                userRepository, refreshTokenRepository, otpCodeRepository, otpService,
                passwordEncoder, jwtService, regionRepository, districtRepository,
                workerProfileRepository, employerProfileRepository, professionRepository,
                walletService, telegramService, otpProperties, otpAttemptTracker, authThrottle);
        profileService = new ProfileService(
                workerProfileRepository, employerProfileRepository, workExperienceRepository,
                regionRepository, districtRepository, professionRepository,
                fileStorageService, userRepository, refreshTokenRepository);
        presenceService = new ChatPresenceService(userRepository, threadRepository, new ObjectMapper());

        me = new User("+998901234567", passwordEncoder.encode("secret123"), Role.WORKER);
        ReflectionTestUtils.setField(me, "id", 1L);
        me.setVerified(true);
    }

    @Test
    void listAndRevokeSessionsMarksCurrentAndBlocksForeignRevoke() {
        String rawCurrent = "current-refresh-token";
        RefreshToken current = new RefreshToken(me, TokenHasher.hash(rawCurrent), Instant.now().plus(7, ChronoUnit.DAYS));
        ReflectionTestUtils.setField(current, "id", 101L);
        current.setDeviceName("Samsung Galaxy A54");
        current.setPlatform("Android");
        current.setIpAddress("185.139.137.42");

        RefreshToken other = new RefreshToken(me, TokenHasher.hash("other-token"), Instant.now().plus(7, ChronoUnit.DAYS));
        ReflectionTestUtils.setField(other, "id", 102L);
        other.setDeviceName("iPhone 15");
        other.setPlatform("iOS");
        other.setIpAddress("94.158.50.10");

        when(refreshTokenRepository.findByUserIdAndRevokedFalseAndExpiresAtAfterOrderByLastUsedAtDescCreatedAtDesc(
                eq(1L), any(Instant.class)))
                .thenReturn(List.of(current, other));

        var list = authService.listSessions(me, rawCurrent);
        assertThat(list).hasSize(2);
        assertThat(list.get(0).current()).isTrue();
        assertThat(list.get(0).ipAddress()).isEqualTo("185.139.137.*");
        assertThat(list.get(1).current()).isFalse();

        // Revoking foreign session fails with Forbidden
        User stranger = new User("+998909999999", "h", Role.WORKER);
        ReflectionTestUtils.setField(stranger, "id", 99L);
        RefreshToken strangerSession = new RefreshToken(stranger, "h", Instant.now().plus(1, ChronoUnit.DAYS));
        ReflectionTestUtils.setField(strangerSession, "id", 200L);
        when(refreshTokenRepository.findById(200L)).thenReturn(Optional.of(strangerSession));

        assertThatThrownBy(() -> authService.revokeSession(me, 200L))
                .isInstanceOf(ApiException.class);

        when(refreshTokenRepository.findById(102L)).thenReturn(Optional.of(other));
        authService.revokeSession(me, 102L);
        assertThat(other.isRevoked()).isTrue();
    }

    @Test
    void changePasswordKeepsCurrentSessionWhenRefreshTokenProvided() {
        String rawCurrent = "my-device-refresh";
        RefreshToken current = new RefreshToken(me, TokenHasher.hash(rawCurrent), Instant.now().plus(7, ChronoUnit.DAYS));
        ReflectionTestUtils.setField(current, "id", 101L);

        when(userRepository.findById(1L)).thenReturn(Optional.of(me));
        when(refreshTokenRepository.findByTokenHashAndRevokedFalse(TokenHasher.hash(rawCurrent)))
                .thenReturn(Optional.of(current));

        authService.changePassword(me, "secret123", "newsecret123", rawCurrent);
        verify(refreshTokenRepository).revokeAllExceptForUser(1L, 101L);
        verify(refreshTokenRepository, never()).revokeAllForUser(1L);
    }

    @Test
    void privacySettingsUpdateAndHideOnlineStatus() {
        when(userRepository.findById(1L)).thenReturn(Optional.of(me));
        when(session.isOpen()).thenReturn(true);
        presenceService.registerSession(1L, session);
        assertThat(presenceService.isOnline(me)).isTrue();

        var updated = profileService.updatePrivacySettings(me, new UpdatePrivacyRequest(false, true));
        assertThat(updated.showOnlineStatus()).isFalse();
        assertThat(updated.hidePhoneInSearch()).isTrue();
        assertThat(presenceService.isOnline(me)).isFalse();
    }

    @Test
    void employerProfileRetainsWorkerProfessionsAndSyncsSharedPersonalFields() {
        Region reg = new Region();
        ReflectionTestUtils.setField(reg, "id", 1L);
        reg.setName("Namangan");
        District dist = new District();
        ReflectionTestUtils.setField(dist, "id", 10L);
        dist.setRegion(reg);
        dist.setName("Namangan tumani");

        Profession prof = new Profession();
        ReflectionTestUtils.setField(prof, "id", 7L);
        prof.setName("Elektrik");
        prof.setCategory("Qurilish");

        WorkerProfile wp = new WorkerProfile();
        ReflectionTestUtils.setField(wp, "id", 50L);
        wp.setUser(me);
        wp.setFirstName("Jasurbek");
        wp.setLastName("Muminov");
        wp.setRegion(reg);
        wp.setDistrict(dist);
        wp.setExperienceYears(5);
        wp.setProfessions(new java.util.HashSet<>(List.of(prof)));

        EmployerProfile ep = new EmployerProfile();
        ReflectionTestUtils.setField(ep, "id", 60L);
        ep.setUser(me);
        ep.setFirstName("Jasurbek");
        ep.setLastName("Muminov");
        ep.setRegion(reg);
        ep.setDistrict(dist);

        me.setRole(Role.EMPLOYER);
        when(userRepository.findById(1L)).thenReturn(Optional.of(me));
        when(employerProfileRepository.findByUserId(1L)).thenReturn(Optional.of(ep));
        when(workerProfileRepository.findByUserId(1L)).thenReturn(Optional.of(wp));

        var updateReq = new ProfileUpdateRequest(
                "Jasur", null, null, null, null, null, null, null, null, null,
                null, null, null, null, null, null, null
        );
        var res = profileService.updateProfile(me, updateReq);

        assertThat(res.hasWorkerProfile()).isTrue();
        assertThat(res.workerProfessions()).hasSize(1);
        assertThat(res.workerProfessions().get(0).id()).isEqualTo(7L);
        assertThat(wp.getFirstName()).isEqualTo("Jasur");
        assertThat(wp.getExperienceYears()).isEqualTo(5);
        assertThat(wp.getProfessions()).hasSize(1);
    }
}
