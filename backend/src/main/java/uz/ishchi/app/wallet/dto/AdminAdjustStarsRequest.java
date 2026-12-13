package uz.ishchi.app.wallet.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record AdminAdjustStarsRequest(
        long amount,
        @NotBlank(message = "Izoh kiritilishi shart")
        @Size(max = 500)
        String note
) {
}
