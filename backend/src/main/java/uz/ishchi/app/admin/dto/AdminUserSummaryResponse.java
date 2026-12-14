package uz.ishchi.app.admin.dto;

import java.math.BigDecimal;
import java.util.List;

public record AdminUserSummaryResponse(
        long jobsCount,
        long activeJobsCount,
        long applicationsCount,
        BigDecimal walletBalance,
        long starsBalance,
        List<AdminJobResponse> recentJobs
) {
}
