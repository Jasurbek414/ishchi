package uz.ishchi.app.wallet.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;

public record PurchaseStarsRequest(
        @Min(value = 1, message = "Kamida 1 ta yulduzcha xarid qilish kerak")
        @Max(value = 100_000, message = "Bir martada ko'pi bilan 100 000 ta yulduzcha xarid qilish mumkin")
        long starsCount
) {
}
