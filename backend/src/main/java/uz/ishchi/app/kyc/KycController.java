package uz.ishchi.app.kyc;

import lombok.RequiredArgsConstructor;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.kyc.dto.KycSubmissionResponse;
import uz.ishchi.app.security.UserPrincipal;

import java.util.concurrent.TimeUnit;

@RestController
@RequestMapping("/api/kyc")
@RequiredArgsConstructor
public class KycController {

    private final KycService kycService;

    @GetMapping
    public KycSubmissionResponse getMyStatus(@AuthenticationPrincipal UserPrincipal principal) {
        return kycService.getMyStatus(principal.getUser());
    }

    @PostMapping(value = "/submit", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public KycSubmissionResponse submit(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(value = "documentType", required = false, defaultValue = "ID_CARD") KycDocumentType documentType,
            @RequestParam(value = "documentNumber", required = false) String documentNumber,
            @RequestParam(value = "fullName", required = false) String fullName,
            @RequestParam("passportFront") MultipartFile passportFront,
            @RequestParam(value = "passportBack", required = false) MultipartFile passportBack,
            @RequestParam("selfie") MultipartFile selfie
    ) {
        return kycService.submit(
                principal.getUser(),
                documentType,
                documentNumber,
                fullName,
                passportFront,
                passportBack,
                selfie
        );
    }

    @GetMapping("/documents/{slot}")
    public ResponseEntity<byte[]> getOwnDocument(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable String slot
    ) {
        FileStorageService.StoredPrivateFile file = kycService.loadOwnerDocument(principal.getUser(), slot);
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(file.contentType()))
                .cacheControl(CacheControl.maxAge(5, TimeUnit.MINUTES).cachePrivate())
                .body(file.bytes());
    }
}
