package uz.ishchi.app.admin.dto;

import jakarta.validation.constraints.NotNull;
import uz.ishchi.app.common.JobStatus;

public record JobStatusRequest(@NotNull JobStatus status) {
}
