package uz.ishchi.app.chat.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record EditMessageRequest(
        @NotBlank(message = "Xabar matni bo'sh bo'lmasligi kerak")
        @Size(max = 4000)
        String text
) {}
