package uz.ishchi.app.settings;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

import java.math.BigDecimal;

/** Single-row table (id is always 1) holding platform-wide feature toggles. */
@Entity
@Table(name = "app_settings")
@Getter
@Setter
@NoArgsConstructor
public class AppSettings {

    @Id
    private Long id = 1L;

    @Column(name = "wallet_enabled", nullable = false)
    private boolean walletEnabled = false;

    @Column(name = "telegram_bot_token")
    private String telegramBotToken;

    @Column(name = "telegram_bot_username")
    private String telegramBotUsername;

    /** Random per-deployment value, unrelated to the bot token; travels in Telegram's header. */
    @Column(name = "telegram_webhook_secret", length = 100)
    private String telegramWebhookSecret;

    @Column(name = "support_phone", length = 20)
    private String supportPhone;

    @Column(name = "support_email", length = 200)
    private String supportEmail;

    @Column(name = "support_telegram", length = 100)
    private String supportTelegram;

    @Column(name = "about_text", columnDefinition = "text")
    private String aboutText;

    @Column(name = "job_posting_fee_enabled", nullable = false)
    private boolean jobPostingFeeEnabled = false;

    @Column(name = "job_posting_fee", nullable = false, precision = 12, scale = 2)
    private BigDecimal jobPostingFee = BigDecimal.ZERO;

    @Column(name = "job_view_fee_enabled", nullable = false)
    private boolean jobViewFeeEnabled = false;

    @Column(name = "job_view_fee", nullable = false, precision = 12, scale = 2)
    private BigDecimal jobViewFee = BigDecimal.ZERO;

    /** What a fresh mobile install shows before the user ever opens theme settings —
     *  {@code LIGHT}, {@code DARK}, or {@code SYSTEM}. */
    @Column(name = "default_theme_mode", nullable = false, length = 10)
    private String defaultThemeMode = "LIGHT";

    /** Hex color (e.g. {@code #0284C7}) seeding the app's default Material color scheme. */
    @Column(name = "default_seed_color", nullable = false, length = 9)
    private String defaultSeedColor = "#0284C7";

    /** Map tile URL template for the mobile app ({z}/{x}/{y}); null means the app's default. */
    @Column(name = "map_tile_url", length = 500)
    private String mapTileUrl;

    /** Attribution shown on the map for the tile source above; null means the default's. */
    @Column(name = "map_attribution", length = 200)
    private String mapAttribution;

    /** Salted hash of the ADMIN_PHONE/ADMIN_PASSWORD pair last applied by {@code AdminSeeder}. */
    @Column(name = "admin_env_fingerprint", length = 100)
    private String adminEnvFingerprint;

    @Column(name = "stars_enabled", nullable = false)
    private boolean starsEnabled = true;

    @Column(name = "star_price_uzs", nullable = false, precision = 12, scale = 2)
    private BigDecimal starPriceUzs = new BigDecimal("100.00");

    @Column(name = "registration_bonus_stars", nullable = false)
    private long registrationBonusStars = 50L;

    @Column(name = "verification_bonus_stars", nullable = false)
    private long verificationBonusStars = 100L;

    @Column(name = "chat_bonus_stars", nullable = false)
    private long chatBonusStars = 2L;

    @Column(name = "daily_chat_bonus_cap", nullable = false)
    private long dailyChatBonusCap = 20L;

    @Column(name = "daily_activity_bonus_stars", nullable = false)
    private long dailyActivityBonusStars = 5L;

    @Column(name = "job_posting_fee_stars", nullable = false)
    private long jobPostingFeeStars = 20L;

    @Column(name = "job_view_fee_stars", nullable = false)
    private long jobViewFeeStars = 5L;

    @Column(name = "allow_star_payment", nullable = false)
    private boolean allowStarPayment = true;
}
