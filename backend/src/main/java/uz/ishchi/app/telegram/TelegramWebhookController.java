package uz.ishchi.app.telegram;

import lombok.extern.slf4j.Slf4j;
import org.springframework.http.ResponseEntity;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import uz.ishchi.app.auth.AuthService;
import uz.ishchi.app.telegram.dto.TelegramUpdate;

@Slf4j
@RestController
@RequestMapping("/api/telegram")
public class TelegramWebhookController {

    private final TelegramService telegramService;
    private final AuthService authService;
    private final TransactionTemplate transactionTemplate;

    public TelegramWebhookController(TelegramService telegramService,
                                      AuthService authService,
                                      PlatformTransactionManager transactionManager) {
        this.telegramService = telegramService;
        this.authService = authService;
        this.transactionTemplate = new TransactionTemplate(transactionManager);
    }

    /**
     * The shared secret arrives in the header Telegram sets from {@code setWebhook}, not in the URL
     * path. It used to be a path variable, which put it in every proxy and web-server access log.
     *
     * IMPORTANT: handleWebhookUpdate is @Transactional. If its DB commit fails AFTER the try-catch,
     * Spring throws an exception that escapes the try block and returns 500 — Telegram then
     * re-delivers the same update forever (Telegram redelivery loop).
     * Fix: wrap the call in TransactionTemplate so commit happens INSIDE the try-catch.
     */
    @PostMapping({"/webhook", "/webhook/{botKey}"})
    public ResponseEntity<Void> webhook(
            @PathVariable(required = false) String botKey,
            @RequestHeader(value = "X-Telegram-Bot-Api-Secret-Token", required = false) String secret,
            @RequestBody TelegramUpdate update) {
        try {
            // TransactionTemplate ensures the DB commit happens inside this try block,
            // so any commit-time exception is caught here — not after — and always returns 200.
            TelegramService.LinkedUser linked = transactionTemplate.execute(status -> {
                try {
                    return telegramService.handleWebhookUpdateNonTx(botKey, secret, update).orElse(null);
                } catch (RuntimeException e) {
                    // Don't roll back for business-logic errors — log and ack instead.
                    status.setRollbackOnly();
                    log.error("Telegram webhook update processing failed (transaction rolled back)", e);
                    return null;
                }
            });
            if (linked != null) {
                authService.sendPendingOtpAfterTelegramLink(linked.user(), linked.pendingPurpose());
            }
        } catch (Exception e) {
            // Catches commit-time exceptions — still return 200 to prevent Telegram redelivery loop.
            log.error("Telegram webhook: unexpected error (commit or OTP send failed)", e);
        }
        // Always 200: Telegram retries on anything else.
        return ResponseEntity.ok().build();
    }
}
