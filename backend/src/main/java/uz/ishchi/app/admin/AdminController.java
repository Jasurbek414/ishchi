package uz.ishchi.app.admin;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import uz.ishchi.app.admin.dto.ActiveRequest;
import uz.ishchi.app.admin.dto.AdminJobResponse;
import uz.ishchi.app.admin.dto.BlockRequest;
import uz.ishchi.app.admin.dto.AdminUserResponse;
import uz.ishchi.app.admin.dto.StatsResponse;
import uz.ishchi.app.admin.dto.TelegramMessageRequest;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.dto.PageResponse;
import uz.ishchi.app.profile.dto.ProfileResponse;
import uz.ishchi.app.telegram.TelegramService;

@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminController {

    private final AdminService adminService;
    private final TelegramService telegramService;

    @GetMapping("/users")
    @PreAuthorize("hasRole('ADMIN')")
    public PageResponse<AdminUserResponse> listUsers(
            @RequestParam(required = false) Role role,
            @RequestParam(required = false) Boolean active,
            @RequestParam(required = false) Boolean verified,
            @RequestParam(required = false) String search,
            Pageable pageable) {
        return PageResponse.of(adminService.listUsers(role, active, verified, search, pageable));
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

    @PostMapping("/users/{id}/telegram-message")
    @PreAuthorize("hasRole('ADMIN')")
    public void sendTelegramMessage(@PathVariable Long id, @Valid @RequestBody TelegramMessageRequest request) {
        telegramService.sendDirectMessage(id, request.text());
    }

    @GetMapping("/jobs")
    @PreAuthorize("hasRole('ADMIN')")
    public PageResponse<AdminJobResponse> listJobs(
            @RequestParam(required = false) JobStatus status,
            @RequestParam(required = false) String search,
            Pageable pageable) {
        return PageResponse.of(adminService.listJobs(status, search, pageable));
    }

    @PatchMapping("/jobs/{id}/blocked")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminJobResponse setJobBlocked(@PathVariable Long id, @Valid @RequestBody BlockRequest request) {
        return adminService.setJobBlocked(id, request.blocked());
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
