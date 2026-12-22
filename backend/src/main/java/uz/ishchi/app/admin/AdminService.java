package uz.ishchi.app.admin;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import uz.ishchi.app.admin.dto.AdminJobApplicationResponse;
import uz.ishchi.app.admin.dto.AdminJobResponse;
import uz.ishchi.app.admin.dto.AdminUserResponse;
import uz.ishchi.app.admin.dto.AdminUserSummaryResponse;
import uz.ishchi.app.admin.dto.StatsResponse;
import uz.ishchi.app.auth.OtpCodeRepository;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.emergency.EmergencyApplicationRepository;
import uz.ishchi.app.emergency.EmergencyApplicationStatus;
import uz.ishchi.app.job.Job;
import uz.ishchi.app.job.JobApplication;
import uz.ishchi.app.job.JobApplicationRepository;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.job.JobImageRepository;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.kyc.KycStatus;
import uz.ishchi.app.kyc.KycVerificationRepository;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.WorkerProfile;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.profile.ProfileService;
import uz.ishchi.app.profile.dto.ProfileResponse;
import uz.ishchi.app.telephony.OperatorTicketRepository;
import uz.ishchi.app.telephony.TicketStatus;
import uz.ishchi.app.telegram.TelegramAwaitingFeedbackRepository;
import uz.ishchi.app.telegram.TelegramFeedbackRepository;
import uz.ishchi.app.telegram.TelegramJobDraftRepository;
import uz.ishchi.app.user.RefreshTokenRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.WalletAccountRepository;
import uz.ishchi.app.wallet.WalletService;

import jakarta.persistence.criteria.JoinType;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class AdminService {

    private final UserRepository userRepository;
    private final JobRepository jobRepository;
    private final WorkerProfileRepository workerProfileRepository;
    private final EmployerProfileRepository employerProfileRepository;
    private final ProfileService profileService;
    private final TelegramFeedbackRepository telegramFeedbackRepository;
    private final WalletAccountRepository walletAccountRepository;
    private final WalletService walletService;
    private final JobImageRepository jobImageRepository;
    private final uz.ishchi.app.report.ReportRepository reportRepository;
    private final FileStorageService fileStorageService;
    private final OtpCodeRepository otpCodeRepository;
    private final TelegramAwaitingFeedbackRepository telegramAwaitingFeedbackRepository;
    private final TelegramJobDraftRepository telegramJobDraftRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final EmergencyApplicationRepository emergencyApplicationRepository;
    private final OperatorTicketRepository operatorTicketRepository;
    private final JobApplicationRepository jobApplicationRepository;
    private final KycVerificationRepository kycVerificationRepository;

    private static final ZoneId ZONE = ZoneId.of("Asia/Tashkent");
    private static final String[] UZ_MONTHS = {
            "yan", "fev", "mar", "apr", "may", "iyn", "iyl", "avg", "sen", "okt", "noy", "dek"
    };

    @Transactional(readOnly = true)
    public Page<AdminUserResponse> listUsers(Role role, Boolean active, Boolean verified, String search, Pageable pageable) {
        return listUsers(role, active, verified, null, null, search, pageable);
    }

    @Transactional(readOnly = true)
    public Page<AdminUserResponse> listUsers(Role role, Boolean active, Boolean verified,
                                             Boolean workerVerified, Long regionId,
                                             String search, Pageable pageable) {
        String cleanSearch = (search != null && search.trim().startsWith("#") && search.trim().length() > 1)
                ? search.trim().substring(1).trim()
                : (search != null ? search.trim() : null);
        Page<User> page = (workerVerified == null && regionId == null)
                ? userRepository.search(role, active, verified, cleanSearch, pageable)
                : userRepository.searchFiltered(role, active, verified, workerVerified, regionId, cleanSearch, pageable);
        Map<Long, RowSummary> summaries = summariesFor(page.getContent());
        return page.map(user -> {
            RowSummary summary = summaries.get(user.getId());
            return toResponse(user, summary);
        });
    }

    private record RowSummary(String fullName, String regionName, String districtName, String avatarUrl,
                               boolean workerVerified, Double ratingAverage, Integer ratingCount) {
    }

    /**
     * Resolves the name and region shown in each table row for the whole page in two queries. This
     * used to run a profile lookup per row, which was defended as "page size is capped at 20" —
     * the cap is a request parameter, so it was never a guarantee.
     */
    private Map<Long, RowSummary> summariesFor(List<User> users) {
        Map<Role, List<Long>> idsByRole = users.stream()
                .filter(u -> u.getRole() == Role.WORKER || u.getRole() == Role.EMPLOYER)
                .collect(Collectors.groupingBy(User::getRole, Collectors.mapping(User::getId, Collectors.toList())));

        Map<Long, RowSummary> summaries = new HashMap<>();
        List<Long> workerIds = idsByRole.getOrDefault(Role.WORKER, List.of());
        if (!workerIds.isEmpty()) {
            workerProfileRepository.findByUserIdIn(workerIds).forEach(p -> summaries.put(p.getUser().getId(),
                    new RowSummary(p.getFirstName() + " " + p.getLastName(), p.getRegion().getName(),
                            p.getDistrict().getName(), p.getAvatarUrl(),
                            p.isVerified(), p.getRatingAverage(), p.getRatingCount())));
        }
        List<Long> employerIds = idsByRole.getOrDefault(Role.EMPLOYER, List.of());
        if (!employerIds.isEmpty()) {
            employerProfileRepository.findByUserIdIn(employerIds).forEach(p -> summaries.put(p.getUser().getId(),
                    new RowSummary(p.getFirstName() + " " + p.getLastName(), p.getRegion().getName(),
                            p.getDistrict().getName(), p.getAvatarUrl(),
                            p.isVerified(), p.getRatingAverage(), p.getRatingCount())));
        }
        return summaries;
    }

    private AdminUserResponse toAdminUserResponse(User user) {
        return toResponse(user, summariesFor(List.of(user)).get(user.getId()));
    }

    private AdminUserResponse toResponse(User user, RowSummary summary) {
        if (summary == null) {
            return AdminUserResponse.from(user, null, null);
        }
        return AdminUserResponse.from(user, summary.fullName(), summary.regionName(), summary.districtName(),
                summary.avatarUrl(), summary.workerVerified(), summary.ratingAverage(), summary.ratingCount());
    }

    @Transactional(readOnly = true)
    public ProfileResponse getUserProfile(Long userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        return profileService.getProfile(user);
    }

    @Transactional
    public AdminUserResponse setUserActive(Long userId, boolean active) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        user.setActive(active);
        return toAdminUserResponse(user);
    }

    /**
     * Permanently removes a worker or employer account together with everything it owns:
     * both profiles, the jobs it posted (with their images, unlocks and applications), ratings,
     * reports, saved searches, its wallet and transaction history, refresh and device tokens.
     * The database's ON DELETE CASCADE rules do the heavy lifting; Telegram feedback the user
     * wrote is kept with its author cleared.
     *
     * Administrator accounts can never be deleted this way, which also rules out an admin
     * deleting themselves or locking everyone out of the panel.
     */
    @Transactional
    public void deleteUser(Long userId) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        if (user.getRole() == Role.ADMIN) {
            throw ApiException.forbidden("Administrator akkauntini o'chirib bo'lmaydi");
        }

        String phone = user.getPhone();
        Long chatId = user.getTelegramChatId();
        Role role = user.getRole();

        // Everything below has to be read BEFORE the delete: afterwards the cascade has already
        // removed the rows these lookups come from. Scalar queries only, so no profile or wallet
        // entities end up in the session pointing at a user row that is about to disappear.
        List<String> files = new ArrayList<>(jobImageRepository.findUrlsByEmployerUserId(userId));
        workerProfileRepository.findAvatarUrlByUserId(userId).ifPresent(files::add);
        employerProfileRepository.findAvatarUrlByUserId(userId).ifPresent(files::add);
        List<String> kycFiles = new ArrayList<>();
        kycVerificationRepository.findByUserId(userId).ifPresent(k -> {
            if (k.getPassportFrontPath() != null) kycFiles.add(k.getPassportFrontPath());
            if (k.getPassportBackPath() != null) kycFiles.add(k.getPassportBackPath());
            if (k.getSelfiePath() != null) kycFiles.add(k.getSelfiePath());
        });
        var balance = walletAccountRepository.findBalanceByUserId(userId).orElse(null);

        try {
            userRepository.deleteUserById(userId);
        } catch (DataIntegrityViolationException e) {
            log.error("Could not delete user id={}: a table still references it", userId, e);
            throw ApiException.conflict("Foydalanuvchini o'chirib bo'lmadi: unga bog'liq ma'lumotlar mavjud");
        }

        otpCodeRepository.deleteByPhone(phone);
        if (chatId != null) {
            // Half-finished bot conversations are keyed by chat id, not by user, so the
            // cascade does not reach them.
            if (telegramAwaitingFeedbackRepository.existsById(chatId)) {
                telegramAwaitingFeedbackRepository.deleteById(chatId);
            }
            if (telegramJobDraftRepository.existsById(chatId)) {
                telegramJobDraftRepository.deleteById(chatId);
            }
        }

        log.warn("Admin deleted user id={} phone={} role={} walletBalance={} files={}",
                userId, phone, role, balance, files.size());

        // Uploads are public URLs, so a deleted person's photo must not outlive the account.
        // deleteAfterCommit only touches disk once the transaction has committed: if it rolls
        // back, the account still exists and must keep its pictures.
        files.forEach(fileStorageService::deleteAfterCommit);
        kycFiles.forEach(fileStorageService::deletePrivateFileAfterCommit);
    }

    @Transactional(readOnly = true)
    public AdminUserSummaryResponse getUserSummary(Long userId) {
        userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));

        long jobsCount = 0;
        long activeJobsCount = 0;
        List<AdminJobResponse> recentJobs = List.of();

        var employerOpt = employerProfileRepository.findByUserId(userId);
        if (employerOpt.isPresent()) {
            Long employerId = employerOpt.get().getId();
            jobsCount = jobRepository.countByEmployerId(employerId);
            activeJobsCount = jobRepository.countByEmployerIdAndStatus(employerId, JobStatus.ACTIVE);
            Specification<Job> spec = (root, query, cb) -> cb.equal(root.get("employer").get("id"), employerId);
            recentJobs = mapJobsWithCounts(jobRepository.findAll(spec, PageRequest.of(0, 5, Sort.by(Sort.Direction.DESC, "id"))).getContent());
        }

        var applicationsPage = jobApplicationRepository.findByWorkerIdOrderByCreatedAtDesc(userId, PageRequest.of(0, 5));
        long applicationsCount = applicationsPage.getTotalElements();
        if (recentJobs.isEmpty() && !applicationsPage.isEmpty()) {
            recentJobs = mapJobsWithCounts(applicationsPage.getContent().stream().map(JobApplication::getJob).toList());
        }

        var wallet = walletService.getWalletByUserId(userId);
        return new AdminUserSummaryResponse(
                jobsCount,
                activeJobsCount,
                applicationsCount,
                wallet.balance(),
                wallet.starsBalance(),
                recentJobs
        );
    }

    @Transactional(readOnly = true)
    public Page<AdminJobResponse> listJobs(JobStatus status, String search, Pageable pageable) {
        return listJobs(status, null, null, null, search, pageable);
    }

    @Transactional(readOnly = true)
    public Page<AdminJobResponse> listJobs(JobStatus status, Long regionId, Long professionId,
                                           Boolean blocked, String search, Pageable pageable) {
        Specification<Job> spec = Specification.where(null);
        if (status != null) {
            spec = spec.and((root, query, cb) -> cb.equal(root.get("status"), status));
        }
        if (regionId != null) {
            spec = spec.and((root, query, cb) -> cb.equal(root.get("region").get("id"), regionId));
        }
        if (professionId != null) {
            spec = spec.and((root, query, cb) -> cb.equal(root.get("profession").get("id"), professionId));
        }
        if (blocked != null) {
            spec = spec.and((root, query, cb) -> cb.equal(root.get("blocked"), blocked));
        }
        if (search != null && !search.isBlank()) {
            String trimmed = search.trim();
            String idToken = trimmed.startsWith("#") ? trimmed.substring(1).trim() : trimmed;
            Long parsedId = null;
            try {
                if (idToken.matches("\\d+")) parsedId = Long.parseLong(idToken);
            } catch (NumberFormatException ignored) {}
            final Long exactId = parsedId;
            String like = "%" + trimmed.toLowerCase() + "%";
            spec = spec.and((root, query, cb) -> {
                var employer = root.join("employer", JoinType.LEFT);
                var employerUser = employer.join("user", JoinType.LEFT);
                var titleOrEmployer = cb.or(
                        cb.like(cb.lower(root.get("title")), like),
                        cb.like(cb.lower(cb.concat(cb.concat(employer.get("firstName"), " "), employer.get("lastName"))), like),
                        cb.like(cb.lower(employerUser.get("phone")), like)
                );
                return exactId != null ? cb.or(cb.equal(root.get("id"), exactId), titleOrEmployer) : titleOrEmployer;
            });
        }
        Page<Job> page = jobRepository.findAll(spec, pageable);
        Map<Long, Long> appCounts = countApplicationsForJobs(page.getContent());
        return page.map(job -> AdminJobResponse.from(job, appCounts.getOrDefault(job.getId(), 0L)));
    }

    private Map<Long, Long> countApplicationsForJobs(List<Job> jobs) {
        if (jobs == null || jobs.isEmpty()) return Map.of();
        List<Long> ids = jobs.stream().map(Job::getId).toList();
        Map<Long, Long> counts = new HashMap<>();
        List<Object[]> rows = jobApplicationRepository.countByJobIdIn(ids);
        if (rows != null) {
            for (Object[] r : rows) {
                if (r != null && r.length >= 2 && r[0] != null && r[1] != null) {
                    counts.put(((Number) r[0]).longValue(), ((Number) r[1]).longValue());
                }
            }
        }
        return counts;
    }

    private List<AdminJobResponse> mapJobsWithCounts(List<Job> jobs) {
        Map<Long, Long> counts = countApplicationsForJobs(jobs);
        return jobs.stream().map(j -> AdminJobResponse.from(j, counts.getOrDefault(j.getId(), 0L))).toList();
    }

    @Transactional
    public AdminJobResponse setJobBlocked(Long jobId, boolean blocked) {
        Job job = jobRepository.findById(jobId)
                .orElseThrow(() -> ApiException.notFound("Buyurtma topilmadi"));
        job.setBlocked(blocked);
        return AdminJobResponse.from(job, jobApplicationRepository.countByJobId(jobId));
    }

    @Transactional
    public AdminJobResponse setJobStatus(Long jobId, JobStatus status) {
        Job job = jobRepository.findById(jobId)
                .orElseThrow(() -> ApiException.notFound("Buyurtma topilmadi"));
        job.setStatus(status);
        return AdminJobResponse.from(job, jobApplicationRepository.countByJobId(jobId));
    }

    @Transactional(readOnly = true)
    public List<AdminJobApplicationResponse> listJobApplications(Long jobId) {
        jobRepository.findById(jobId)
                .orElseThrow(() -> ApiException.notFound("Buyurtma topilmadi"));
        List<JobApplication> apps = jobApplicationRepository.findByJobIdOrderByCreatedAtDesc(jobId);
        if (apps.isEmpty()) return List.of();
        List<Long> workerIds = apps.stream().map(a -> a.getWorker().getId()).distinct().toList();
        Map<Long, WorkerProfile> profileByUserId = workerProfileRepository.findByUserIdIn(workerIds).stream()
                .collect(Collectors.toMap(p -> p.getUser().getId(), p -> p, (a, b) -> a));
        return apps.stream().map(app -> {
            User w = app.getWorker();
            WorkerProfile wp = profileByUserId.get(w.getId());
            String name = wp != null ? (wp.getFirstName() + " " + wp.getLastName()).trim() : w.getPhone();
            String region = wp != null && wp.getRegion() != null ? wp.getRegion().getName() : null;
            return new AdminJobApplicationResponse(
                    app.getId(),
                    w.getId(),
                    name,
                    w.getPhone(),
                    wp != null ? wp.getAvatarUrl() : null,
                    region,
                    wp != null ? wp.getRatingAverage() : null,
                    wp != null ? wp.getRatingCount() : null,
                    wp != null && wp.isVerified(),
                    app.getStatus(),
                    app.getCreatedAt()
            );
        }).toList();
    }

    @Transactional
    public void deleteJob(Long jobId) {
        Job job = jobRepository.findById(jobId)
                .orElseThrow(() -> ApiException.notFound("Buyurtma topilmadi"));
        // The employer's own delete path cleans the image files up; this one did not, so a job
        // removed by an admin left its uploads behind.
        jobImageRepository.findByJobIdOrderByCreatedAtAsc(job.getId())
                .forEach(image -> fileStorageService.deleteAfterCommit(image.getUrl()));
        jobRepository.delete(job);
    }

    /**
     * Marks a worker as checked by a human. In a market with no trust infrastructure this is the one
     * signal the platform itself can vouch for, so it is deliberately not derivable from activity.
     */
    @Transactional
    public AdminUserResponse setWorkerVerified(Long userId, boolean verified) {
        User user = userRepository.findById(userId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        WorkerProfile workerProfile = workerProfileRepository.findByUserId(userId).orElse(null);
        EmployerProfile employerProfile = employerProfileRepository.findByUserId(userId).orElse(null);
        if (workerProfile == null && employerProfile == null) {
            throw ApiException.notFound("Foydalanuvchi profili topilmadi");
        }
        Instant verifiedAt = verified ? Instant.now() : null;
        if (workerProfile != null) {
            workerProfile.setVerified(verified);
            workerProfile.setVerifiedAt(verifiedAt);
        }
        if (employerProfile != null) {
            employerProfile.setVerified(verified);
            employerProfile.setVerifiedAt(verifiedAt);
        }
        if (verified) {
            walletService.awardVerificationBonus(user);
        }
        return toAdminUserResponse(user);
    }

    @Transactional(readOnly = true)
    public StatsResponse stats() {
        return stats(30);
    }

    @Transactional(readOnly = true)
    public StatsResponse stats(int requestedDays) {
        int days = Math.max(7, Math.min(requestedDays, 90));
        LocalDate today = LocalDate.now(ZONE);
        Instant startOfToday = today.atStartOfDay(ZONE).toInstant();
        Instant startOfYesterday = today.minusDays(1).atStartOfDay(ZONE).toInstant();
        LocalDate seriesStart = today.minusDays(days - 1L);
        Instant currentPeriodStart = seriesStart.atStartOfDay(ZONE).toInstant();
        Instant prevPeriodStart = seriesStart.minusDays(days).atStartOfDay(ZONE).toInstant();

        Map<String, Long> jobsByStatus = new LinkedHashMap<>();
        for (JobStatus status : JobStatus.values()) {
            jobsByStatus.put(status.name(), jobRepository.countByStatus(status));
        }

        long curUsers = userRepository.countByCreatedAtAfter(currentPeriodStart);
        long prevUsers = userRepository.countByCreatedAtBetween(prevPeriodStart, currentPeriodStart);
        long curWorkers = userRepository.countByRoleAndCreatedAtAfter(Role.WORKER, currentPeriodStart);
        long prevWorkers = userRepository.countByRoleAndCreatedAtBetween(Role.WORKER, prevPeriodStart, currentPeriodStart);
        long curJobs = jobRepository.countByCreatedAtAfter(currentPeriodStart);
        long prevJobs = jobRepository.countByCreatedAtBetween(prevPeriodStart, currentPeriodStart);

        Map<LocalDate, Long> newUsersByDay = toDateCountMap(userRepository.countNewUsersGroupedByDay(currentPeriodStart));
        Map<LocalDate, Long> activeUsersByDay = toDateCountMap(refreshTokenRepository.countActiveUsersGroupedByDay(currentPeriodStart));

        List<StatsResponse.DailyGrowthPoint> growthSeries = new ArrayList<>(days);
        for (int i = 0; i < days; i++) {
            LocalDate d = seriesStart.plusDays(i);
            long newCount = newUsersByDay.getOrDefault(d, 0L);
            long activeCount = Math.max(newCount, activeUsersByDay.getOrDefault(d, 0L));
            growthSeries.add(new StatsResponse.DailyGrowthPoint(
                    d.toString(),
                    formatShortUzDate(d),
                    newCount,
                    activeCount
            ));
        }

        List<AdminJobResponse> recentJobs = listJobs(
                null, null, PageRequest.of(0, 5, Sort.by(Sort.Direction.DESC, "id"))
        ).getContent();
        List<AdminUserResponse> recentUsers = listUsers(
                null, null, null, null, PageRequest.of(0, 8, Sort.by(Sort.Direction.DESC, "id"))
        ).getContent().stream().filter(u -> u.role() != Role.ADMIN).limit(5).toList();

        return new StatsResponse(
                userRepository.count(),
                userRepository.countByRole(Role.WORKER),
                userRepository.countByRole(Role.EMPLOYER),
                jobRepository.countByStatusAndBlockedFalse(JobStatus.ACTIVE),
                userRepository.countByCreatedAtAfter(startOfToday),
                jobRepository.countByCreatedAtAfter(startOfToday),
                userRepository.countByCreatedAtBetween(startOfYesterday, startOfToday),
                jobRepository.countByCreatedAtBetween(startOfYesterday, startOfToday),
                userRepository.countByActiveFalse(),
                userRepository.countByTelegramChatIdIsNotNull(),
                telegramFeedbackRepository.countByResolvedFalse(),
                reportRepository.countByResolvedFalse(),
                walletAccountRepository.sumAllBalances(),
                jobsByStatus,
                userRepository.countByRoleAndActiveTrue(Role.WORKER),
                jobRepository.count(),
                workerProfileRepository.countByVerifiedFalse(),
                emergencyApplicationRepository.countByStatus(EmergencyApplicationStatus.PENDING),
                operatorTicketRepository.countByStatus(TicketStatus.NEW),
                walletAccountRepository.sumAllStarsBalances(),
                kycVerificationRepository.countByStatus(KycStatus.PENDING),
                growthPercent(curUsers, prevUsers),
                growthPercent(curWorkers, prevWorkers),
                growthPercent(curJobs, prevJobs),
                growthSeries,
                recentJobs,
                recentUsers
        );
    }

    private static double growthPercent(long current, long previous) {
        if (previous <= 0) {
            return current > 0 ? 100.0 : 0.0;
        }
        return Math.round(((double) (current - previous) / previous) * 1000.0) / 10.0;
    }

    private static String formatShortUzDate(LocalDate d) {
        return String.format("%02d-%s", d.getDayOfMonth(), UZ_MONTHS[d.getMonthValue() - 1]);
    }

    private static Map<LocalDate, Long> toDateCountMap(List<Object[]> rows) {
        Map<LocalDate, Long> map = new HashMap<>();
        if (rows == null) return map;
        for (Object[] row : rows) {
            if (row == null || row.length < 2 || row[0] == null || row[1] == null) continue;
            LocalDate day;
            if (row[0] instanceof LocalDate ld) {
                day = ld;
            } else if (row[0] instanceof java.sql.Date sd) {
                day = sd.toLocalDate();
            } else {
                day = LocalDate.parse(row[0].toString().substring(0, 10));
            }
            long count = ((Number) row[1]).longValue();
            map.put(day, count);
        }
        return map;
    }
}
