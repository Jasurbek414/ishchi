package uz.ishchi.app.profile.dto;

public record UpdatePrivacyRequest(
        Boolean showOnlineStatus,
        Boolean hidePhoneInSearch
) {}
