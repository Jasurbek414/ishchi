package uz.ishchi.app.admin;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import uz.ishchi.app.auth.OtpCodeRepository;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.emergency.EmergencyApplicationRepository;
import uz.ishchi.app.emergency.EmergencyApplicationStatus;
import uz.ishchi.app.job.JobApplicationRepository;
import uz.ishchi.app.job.JobImageRepository;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.kyc.KycVerificationRepository;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.ProfileService;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.report.ReportRepository;
import uz.ishchi.app.telegram.TelegramAwaitingFeedbackRepository;
import uz.ishchi.app.telegram.TelegramFeedbackRepository;
import uz.ishchi.app.telegram.TelegramJobDraftRepository;
import uz.ishchi.app.telephony.OperatorTicketRepository;
import uz.ishchi.app.telephony.TicketStatus;
import uz.ishchi.app.user.RefreshTokenRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.WalletAccount;
import uz.ishchi.app.wallet.WalletAccountRepository;
import uz.ishchi.app.wallet.WalletService;
import uz.ishchi.app.wallet.dto.WalletResponse;

import java.math.BigDecimal;
import java.sql.Date;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class AdminStatsTest {

    @Mock private UserRepository userRepository;
    @Mock private JobRepository jobRepository;
    @Mock private WorkerProfileRepository workerProfileRepository;
    @Mock private EmployerProfileRepository employerProfileRepository;
    @Mock private ProfileService profileService;
    @Mock private TelegramFeedbackRepository telegramFeedbackRepository;
    @Mock private WalletAccountRepository walletAccountRepository;
    @Mock private WalletService walletService;
    @Mock private JobImageRepository jobImageRepository;
    @Mock private ReportRepository reportRepository;
    @Mock private FileStorageService fileStorageService;
    @Mock private OtpCodeRepository otpCodeRepository;
    @Mock private TelegramAwaitingFeedbackRepository telegramAwaitingFeedbackRepository;
    @Mock private TelegramJobDraftRepository telegramJobDraftRepository;
    @Mock private RefreshTokenRepository refreshTokenRepository;
    @Mock private EmergencyApplicationRepository emergencyApplicationRepository;
    @Mock private OperatorTicketRepository operatorTicketRepository;
    @Mock private JobApplicationRepository jobApplicationRepository;
    @Mock private KycVerificationRepository kycVerificationRepository;

    private AdminService createService() {
        return new AdminService(
                userRepository, jobRepository, workerProfileRepository, employerProfileRepository,
                profileService, telegramFeedbackRepository, walletAccountRepository, walletService,
                jobImageRepository, reportRepository, fileStorageService, otpCodeRepository,
                telegramAwaitingFeedbackRepository, telegramJobDraftRepository,
                refreshTokenRepository, emergencyApplicationRepository, operatorTicketRepository,
                jobApplicationRepository, kycVerificationRepository
        );
    }

    @SuppressWarnings("unchecked")
    @Test
    void statsBuildsGrowthSeriesModerationCountsAndPercentages() {
        AdminService service = createService();

        LocalDate today = LocalDate.now(ZoneId.of("Asia/Tashkent"));
        when(userRepository.count()).thenReturn(120L);
        when(userRepository.countByRole(Role.WORKER)).thenReturn(80L);
        when(userRepository.countByRoleAndActiveTrue(Role.WORKER)).thenReturn(75L);
        when(userRepository.countByRole(Role.EMPLOYER)).thenReturn(40L);
        when(jobRepository.count()).thenReturn(65L);
        when(jobRepository.countByStatus(any())).thenReturn(10L);
        when(jobRepository.countByStatusAndBlockedFalse(JobStatus.ACTIVE)).thenReturn(22L);
        when(userRepository.countByCreatedAtAfter(any())).thenReturn(25L);
        when(userRepository.countByCreatedAtBetween(any(), any())).thenReturn(20L);
        when(jobRepository.countByCreatedAtAfter(any())).thenReturn(15L);
        when(jobRepository.countByCreatedAtBetween(any(), any())).thenReturn(10L);
        when(userRepository.countByRoleAndCreatedAtAfter(any(), any())).thenReturn(12L);
        when(userRepository.countByRoleAndCreatedAtBetween(any(), any(), any())).thenReturn(10L);
        when(workerProfileRepository.countByVerifiedFalse()).thenReturn(14L);
        when(emergencyApplicationRepository.countByStatus(EmergencyApplicationStatus.PENDING)).thenReturn(3L);
        when(operatorTicketRepository.countByStatus(TicketStatus.NEW)).thenReturn(5L);
        when(reportRepository.countByResolvedFalse()).thenReturn(7L);
        when(telegramFeedbackRepository.countByResolvedFalse()).thenReturn(4L);
        when(walletAccountRepository.sumAllBalances()).thenReturn(new BigDecimal("1500000.00"));
        when(walletAccountRepository.sumAllStarsBalances()).thenReturn(4200L);
        when(userRepository.countNewUsersGroupedByDay(any(Instant.class)))
                .thenReturn(List.<Object[]>of(new Object[]{Date.valueOf(today), 6L}));
        when(refreshTokenRepository.countActiveUsersGroupedByDay(any(Instant.class)))
                .thenReturn(List.<Object[]>of(new Object[]{Date.valueOf(today), 19L}));
        when(jobRepository.findAll(any(Specification.class), any(Pageable.class))).thenReturn(Page.empty());
        when(userRepository.search(any(), any(), any(), any(), any(Pageable.class))).thenReturn(Page.empty());

        var res = service.stats(30);

        assertThat(res.activeWorkers()).isEqualTo(75L);
        assertThat(res.unverifiedWorkers()).isEqualTo(14L);
        assertThat(res.pendingContracts()).isEqualTo(3L);
        assertThat(res.openTickets()).isEqualTo(5L);
        assertThat(res.totalStarsBalance()).isEqualTo(4200L);
        assertThat(res.usersGrowthPct()).isEqualTo(25.0);
        assertThat(res.jobsGrowthPct()).isEqualTo(50.0);
        assertThat(res.userGrowthSeries()).hasSize(30);
        var lastPoint = res.userGrowthSeries().get(29);
        assertThat(lastPoint.date()).isEqualTo(today.toString());
        assertThat(lastPoint.newUsers()).isEqualTo(6L);
        assertThat(lastPoint.activeUsers()).isEqualTo(19L);
    }

    @Test
    void filteredUserSearchAndUserSummaryWorkCleanly() {
        AdminService service = createService();

        when(userRepository.searchFiltered(any(), any(), any(), eq(false), eq(7L), eq("42"), any(Pageable.class)))
                .thenReturn(Page.empty());
        var page = service.listUsers(Role.WORKER, true, null, false, 7L, "#42", Pageable.ofSize(10));
        assertThat(page).isEmpty();
        verify(userRepository).searchFiltered(eq(Role.WORKER), eq(true), eq(null), eq(false), eq(7L), eq("42"), any(Pageable.class));

        User u = new User();
        when(userRepository.findById(5L)).thenReturn(Optional.of(u));
        when(employerProfileRepository.findByUserId(5L)).thenReturn(Optional.empty());
        when(jobApplicationRepository.findByWorkerIdOrderByCreatedAtDesc(eq(5L), any(Pageable.class)))
                .thenReturn(Page.empty());
        WalletAccount wa = new WalletAccount();
        wa.setBalance(new BigDecimal("125000.00"));
        wa.setStarsBalance(320L);
        when(walletService.getWalletByUserId(5L)).thenReturn(WalletResponse.from(wa));

        var summary = service.getUserSummary(5L);
        assertThat(summary.walletBalance()).isEqualByComparingTo("125000.00");
        assertThat(summary.starsBalance()).isEqualTo(320L);
        assertThat(summary.applicationsCount()).isZero();
    }
}
