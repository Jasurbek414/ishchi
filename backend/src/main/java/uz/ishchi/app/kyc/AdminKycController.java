package uz.ishchi.app.kyc;

import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.dto.PageResponse;
import uz.ishchi.app.kyc.dto.AdminKycSubmissionResponse;
import uz.ishchi.app.kyc.dto.KycDecisionRequest;
import uz.ishchi.app.kyc.dto.KycStatsResponse;
import uz.ishchi.app.security.UserPrincipal;

import java.util.concurrent.TimeUnit;

@RestController
@RequestMapping("/api/admin/kyc")
@RequiredArgsConstructor
public class AdminKycController {

    private final KycService kycService;

    @GetMapping("/stats")
    @PreAuthorize("hasRole('ADMIN')")
    public KycStatsResponse stats() {
        return kycService.getAdminStats();
    }

    @GetMapping("/submissions")
    @PreAuthorize("hasRole('ADMIN')")
    public PageResponse<AdminKycSubmissionResponse> listSubmissions(
            @RequestParam(required = false) KycStatus status,
            @RequestParam(required = false) String search,
            Pageable pageable
    ) {
        return PageResponse.of(kycService.listSubmissions(status, search, pageable));
    }

    @GetMapping("/submissions/{id}/documents/{slot}")
    @PreAuthorize("hasRole('ADMIN')")
    public ResponseEntity<byte[]> getSubmissionDocument(
            @PathVariable Long id,
            @PathVariable String slot
    ) {
        FileStorageService.StoredPrivateFile file = kycService.loadAdminDocument(id, slot);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(file.contentType()))
                .cacheControl(CacheControl.maxAge(5, TimeUnit.MINUTES).cachePrivate())
                .body(file.bytes());
    }

    @PostMapping("/submissions/{id}/approve")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminKycSubmissionResponse approve(
            @PathVariable Long id,
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestBody(required = false) KycDecisionRequest request
    ) {
        return kycService.approve(id, principal.getUser(), request != null ? request.adminNotes() : null);
    }

    @PostMapping("/submissions/{id}/reject")
    @PreAuthorize("hasRole('ADMIN')")
    public AdminKycSubmissionResponse reject(
            @PathVariable Long id,
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestBody(required = false) KycDecisionRequest request
    ) {
        return kycService.reject(
                id,
                principal.getUser(),
                request != null ? request.reason() : null,
                request != null ? request.adminNotes() : null
        );
    }
}
