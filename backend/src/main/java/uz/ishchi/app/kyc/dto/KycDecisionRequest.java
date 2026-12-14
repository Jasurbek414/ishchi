package uz.ishchi.app.kyc.dto;

public record KycDecisionRequest(
        String reason,
        String adminNotes
) {
}
