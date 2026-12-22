package uz.ishchi.app.admin.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import uz.ishchi.app.common.JobType;
import uz.ishchi.app.common.PaymentType;

import java.math.BigDecimal;

public record AdminJobUpdateRequest(
        @Size(max = 200) String title,
        @Size(max = 4000) String description,
        Long professionId,
        Long regionId,
        Long districtId,
        @DecimalMin(value = "0.0", inclusive = false) BigDecimal payment,
        PaymentType paymentType,
        JobType jobType,
        @Min(1) Integer workersNeeded,
        Boolean urgent
) {}
