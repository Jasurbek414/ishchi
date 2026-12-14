package uz.ishchi.app.kyc.dto;

public record KycStatsResponse(
        long pendingCount,
        long approvedCount,
        long rejectedCount,
        long totalCount
) {
}
