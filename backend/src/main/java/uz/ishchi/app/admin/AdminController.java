package uz.ishchi.app.admin;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import uz.ishchi.app.admin.dto.ActiveRequest;
import uz.ishchi.app.admin.dto.AdminJobApplicationResponse;
import uz.ishchi.app.admin.dto.AdminJobCreateRequest;
import uz.ishchi.app.admin.dto.AdminJobResponse;
import uz.ishchi.app.admin.dto.AdminJobUpdateRequest;
import uz.ishchi.app.admin.dto.AdminUserSummaryResponse;
import uz.ishchi.app.admin.dto.BlockRequest;
import uz.ishchi.app.admin.dto.AdminUserResponse;
import uz.ishchi.app.admin.dto.JobStatusRequest;
import uz.ishchi.app.admin.dto.StatsResponse;
import uz.ishchi.app.admin.dto.TelegramMessageRequest;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.dto.PageResponse;
import uz.ishchi.app.profile.dto.ProfileResponse;
import uz.ishchi.app.telegram.TelegramService;

import java.util.List;

@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminController {

    private final AdminService adminService;
    private final AdminJobService adminJobService;
    private final TelegramService telegramService;

    @GetMapping("/users")
    @PreAuthorize("hasRole('ADMIN')")
    public PageResponse<AdminUserResponse> listUsers(
            @RequestParam(required = false) Role role,
            @RequestParam(required = false) Boolean active,
            @RequestParam(required = false) Boolean verified,
            @RequestParam(required = false) Boolean workerVerified,
            @RequestParam(required = false) Long regionId,
            @RequestParam(required = false) String search,
            Pageable pageable) {
        return PageResponse.of(adminService.listUsers(role, active, verified, workerVerified, regionId, search, pageable));
    }

    @PatchMapping("/users/{id}/active")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminUserResponse setUserActive(@PathVariable Long id, @Valid @RequestBody ActiveRequest request) {
        return adminService.setUserActive(id, request.active());
    }

    @PatchMapping("/users/{id}/verified")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminUserResponse setWorkerVerified(@PathVariable Long id, @RequestParam boolean verified) {
        return adminService.setWorkerVerified(id, verified);
    }

    @DeleteMapping("/users/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public void deleteUser(@PathVariable Long id) {
        adminService.deleteUser(id);
    }

    @GetMapping("/users/{id}/profile")
    @PreAuthorize("hasRole('ADMIN')")
    public ProfileResponse getUserProfile(@PathVariable Long id) {
        return adminService.getUserProfile(id);
    }

    @GetMapping("/users/{id}/summary")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminUserSummaryResponse getUserSummary(@PathVariable Long id) {
        return adminService.getUserSummary(id);
    }

    @PostMapping("/users/{id}/telegram-message")
    @PreAuthorize("hasRole('ADMIN')")
    public void sendTelegramMessage(@PathVariable Long id, @Valid @RequestBody TelegramMessageRequest request) {
        telegramService.sendDirectMessage(id, request.text());
    }

    @GetMapping("/jobs")
    @PreAuthorize("hasRole('ADMIN')")
    public PageResponse<AdminJobResponse> listJobs(
            @RequestParam(required = false) JobStatus status,
            @RequestParam(required = false) Long regionId,
            @RequestParam(required = false) Long professionId,
            @RequestParam(required = false) Boolean blocked,
            @RequestParam(required = false) String search,
            Pageable pageable) {
        return PageResponse.of(adminService.listJobs(status, regionId, professionId, blocked, search, pageable));
    }

    @PostMapping("/jobs")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminJobResponse createJob(@Valid @RequestBody AdminJobCreateRequest request) {
        return adminJobService.createJob(request);
    }

    @PatchMapping("/jobs/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminJobResponse updateJob(@PathVariable Long id, @Valid @RequestBody AdminJobUpdateRequest request) {
        return adminJobService.updateJob(id, request);
    }

    @PatchMapping("/jobs/{id}/blocked")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminJobResponse setJobBlocked(@PathVariable Long id, @Valid @RequestBody BlockRequest request) {
        return adminService.setJobBlocked(id, request.blocked());
    }

    @PatchMapping("/jobs/{id}/status")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminJobResponse setJobStatus(@PathVariable Long id, @Valid @RequestBody JobStatusRequest request) {
        return adminService.setJobStatus(id, request.status());
    }

    @GetMapping("/jobs/{id}/applications")
    @PreAuthorize("hasRole('ADMIN')")
    public List<AdminJobApplicationResponse> listJobApplications(@PathVariable Long id) {
        return adminService.listJobApplications(id);
    }

    @DeleteMapping("/jobs/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public void deleteJob(@PathVariable Long id) {
        adminService.deleteJob(id);
    }

    @GetMapping("/stats")
    @PreAuthorize("hasAnyRole('ADMIN', 'OPERATOR')")
    public StatsResponse stats(@RequestParam(defaultValue = "30") int days) {
        return adminService.stats(days);
    }
}
