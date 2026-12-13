package uz.ishchi.app.profile.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import uz.ishchi.app.common.WorkPreference;

import java.util.List;

public record ProfileUpdateRequest(
        @Size(max = 100) String firstName,
        @Size(max = 100) String lastName,
        @Size(max = 33) String username,
        Boolean clearUsername,
        Long regionId,
        Long districtId,
        @Size(max = 2000) String about,
        @Min(0) @Max(70) Integer experienceYears,
        Boolean available,
        List<Long> professionIds,
        Double latitude,
        Double longitude,
        WorkPreference workPreference,
        Boolean hasDriverLicense,
        @Size(max = 50) String driverLicenseCategories,
        /**
         * "Bugun bo'shman". True sets availability to expire at the end of today in Tashkent; false
         * clears it. Absent leaves it alone, so an unrelated profile edit does not reset it.
         */
        Boolean availableToday,
        /** True removes the place from the map (latitude/longitude null would mean "unchanged"). */
        Boolean clearLocation
) {
}
