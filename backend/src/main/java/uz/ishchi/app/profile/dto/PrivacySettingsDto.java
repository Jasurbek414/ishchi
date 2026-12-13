package uz.ishchi.app.profile.dto;

public record PrivacySettingsDto(
        boolean showOnlineStatus,
        boolean hidePhoneInSearch
) {}
