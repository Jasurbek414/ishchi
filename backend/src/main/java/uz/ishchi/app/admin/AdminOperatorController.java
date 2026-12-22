package uz.ishchi.app.admin;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import uz.ishchi.app.admin.dto.ActiveRequest;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.user.RefreshTokenRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;

import java.time.Instant;
import java.util.List;

/** Manages Call-Center operator accounts from the admin settings page. */
@RestController
@RequestMapping("/api/admin/operators")
@RequiredArgsConstructor
@PreAuthorize("hasRole('ADMIN')")
public class AdminOperatorController {

    private static final int MIN_PASSWORD = 8;

    private final UserRepository userRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;

    public record OperatorAccountResponse(
            Long id,
            String phone,
            boolean active,
            Instant lastSeenAt,
            Instant createdAt
    ) {
        static OperatorAccountResponse from(User u) {
            return new OperatorAccountResponse(u.getId(), u.getPhone(), u.isActive(), u.getLastSeenAt(), u.getCreatedAt());
        }
    }

    public record CreateOperatorRequest(
            @NotBlank(message = "Telefon raqamini kiriting")
            @Pattern(regexp = "\\+\\d{7,15}", message = "Telefon + va 7–15 ta raqamdan iborat bo'lishi kerak")
            String phone,
            @NotBlank(message = "Parolni kiriting")
            @Size(min = MIN_PASSWORD, max = 100, message = "Parol kamida 8 belgidan iborat bo'lsin")
            String password
    ) {}

    public record ResetPasswordRequest(
            @NotBlank(message = "Yangi parolni kiriting")
            @Size(min = MIN_PASSWORD, max = 100, message = "Parol kamida 8 belgidan iborat bo'lsin")
            String newPassword
    ) {}

    @GetMapping
    @Transactional(readOnly = true)
    public List<OperatorAccountResponse> list() {
        return userRepository.findByRole(Role.OPERATOR, Sort.by(Sort.Direction.DESC, "id"))
                .stream()
                .map(OperatorAccountResponse::from)
                .toList();
    }

    @PostMapping
    @Transactional
    public OperatorAccountResponse create(@Valid @RequestBody CreateOperatorRequest request) {
        String phone = request.phone().trim();
        if (userRepository.existsByPhone(phone)) {
            throw ApiException.conflict("Bu telefon raqam bilan foydalanuvchi allaqachon mavjud");
        }
        User operator = new User(phone, passwordEncoder.encode(request.password()), Role.OPERATOR);
        operator.setVerified(true);
        operator.setRegistered(true);
        operator.setActive(true);
        return OperatorAccountResponse.from(userRepository.save(operator));
    }

    @PatchMapping("/{id}/active")
    @Transactional
    public OperatorAccountResponse setActive(@PathVariable Long id, @Valid @RequestBody ActiveRequest request) {
        User operator = loadOperator(id);
        operator.setActive(request.active());
        if (!request.active()) {
            refreshTokenRepository.revokeAllForUser(operator.getId());
        }
        return OperatorAccountResponse.from(userRepository.save(operator));
    }

    @PatchMapping("/{id}/password")
    @Transactional
    public void resetPassword(@PathVariable Long id, @Valid @RequestBody ResetPasswordRequest request) {
        User operator = loadOperator(id);
        operator.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        refreshTokenRepository.revokeAllForUser(operator.getId());
        userRepository.save(operator);
    }

    @DeleteMapping("/{id}")
    @Transactional
    public void delete(@PathVariable Long id) {
        User operator = loadOperator(id);
        refreshTokenRepository.revokeAllForUser(operator.getId());
        userRepository.deleteUserById(operator.getId());
    }

    private User loadOperator(Long id) {
        User user = userRepository.findById(id)
                .orElseThrow(() -> ApiException.notFound("Operator topilmadi"));
        if (user.getRole() != Role.OPERATOR) {
            throw ApiException.badRequest("Bu foydalanuvchi operator emas");
        }
        return user;
    }
}
