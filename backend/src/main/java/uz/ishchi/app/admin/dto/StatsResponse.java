package uz.ishchi.app.admin.dto;

import java.math.BigDecimal;
import java.util.List;
import java.util.Map;

public record StatsResponse(
        long totalUsers,
        long totalWorkers,
        long totalEmployers,
        long activeJobs,
        long newUsersToday,
        long newJobsToday,
        /*
         * Yesterday's figures, so today's can be read as up or down. "12 new users" on its own says
         * nothing about whether that is a good day — which is what the dashboard was asking the
         * reader to guess.
         */
        long newUsersYesterday,
        long newJobsYesterday,
        long blockedUsers,
        long telegramLinkedUsers,
        long pendingFeedback,
        long openReports,
        BigDecimal walletTotalBalance,
        Map<String, Long> jobsByStatus,
        long activeWorkers,
        long totalJobs,
        long unverifiedWorkers,
        long pendingContracts,
        long openTickets,
        long totalStarsBalance,
        long kycPendingCount,
        double usersGrowthPct,
        double workersGrowthPct,
        double jobsGrowthPct,
        List<DailyGrowthPoint> userGrowthSeries,
        List<AdminJobResponse> recentJobs,
        List<AdminUserResponse> recentUsers
) {
    public record DailyGrowthPoint(String date, String label, long newUsers, long activeUsers) {
    }
}
