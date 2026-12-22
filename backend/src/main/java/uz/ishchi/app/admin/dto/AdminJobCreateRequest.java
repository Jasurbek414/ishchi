package uz.ishchi.app.admin.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import uz.ishchi.app.common.JobType;
import uz.ishchi.app.common.PaymentType;

import java.math.BigDecimal;

public record AdminJobCreateRequest(
        @NotBlank(message = "Buyurtma nomini kiriting") @Size(max = 200) String title,
        @NotBlank(message = "Tavsifni kiriting") @Size(max = 4000) String description,
        @NotNull(message = "Kasbni tanlang") Long professionId,
        @NotNull(message = "Viloyatni tanlang") Long regionId,
        @NotNull(message = "Tumanni tanlang") Long districtId,
        @NotNull(message = "Narxni kiriting") @DecimalMin(value = "0.0", inclusive = false) BigDecimal payment,
        @NotNull(message = "To'lov turini tanlang") PaymentType paymentType,
        @NotNull(message = "Ish turini tanlang") JobType jobType,
        @Min(1) Integer workersNeeded,
        Boolean urgent,
        String employerPhone
) {}
