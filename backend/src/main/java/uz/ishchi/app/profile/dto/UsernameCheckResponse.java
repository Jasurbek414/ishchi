package uz.ishchi.app.profile.dto;

public record UsernameCheckResponse(
        String username,
        boolean available,
        String message
) {
}
