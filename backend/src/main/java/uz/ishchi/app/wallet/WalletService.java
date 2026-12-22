package uz.ishchi.app.wallet;

import lombok.RequiredArgsConstructor;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.TransactionType;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.WorkerProfile;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.settings.AppSettings;
import uz.ishchi.app.settings.AppSettingsService;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.dto.AdminStarTransactionResponse;
import uz.ishchi.app.wallet.dto.AdminTransactionResponse;
import uz.ishchi.app.wallet.dto.StarTransactionResponse;
import uz.ishchi.app.wallet.dto.TransactionResponse;
import uz.ishchi.app.wallet.dto.WalletResponse;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

@Service
@RequiredArgsConstructor
public class WalletService {

    private final WalletAccountRepository walletAccountRepository;
    private final WalletTransactionRepository walletTransactionRepository;
    private final StarTransactionRepository starTransactionRepository;
    private final UserRepository userRepository;
    private final PaymentGatewayService paymentGatewayService;
    private final WorkerProfileRepository workerProfileRepository;
    private final EmployerProfileRepository employerProfileRepository;
    private final AppSettingsService appSettingsService;

    private static final Logger log = LoggerFactory.getLogger(WalletService.class);
    private static final ZoneId TASHKENT = ZoneId.of("Asia/Tashkent");

    /** balance is numeric(14,2), so an unbounded amount could overflow the column. */
    private static final BigDecimal MAX_TOPUP = new BigDecimal("100000000");

    @Transactional
    public WalletAccount createForUser(User user) {
        return walletAccountRepository.findByUserId(user.getId())
                .orElseGet(() -> {
                    try {
                        return walletAccountRepository.save(new WalletAccount(user));
                    } catch (org.springframework.dao.DataIntegrityViolationException e) {
                        return walletAccountRepository.findByUserId(user.getId()).orElseThrow(() -> e);
                    }
                });
    }

    @Transactional
    public WalletResponse getWallet(User user) {
        AppSettings settings = appSettingsService.getRaw();
        WalletAccount wallet = getOrCreateWithLock(user);
        grantEligibleBonuses(user, wallet, settings);
        return WalletResponse.from(wallet, settings, todayTashkent());
    }

    @Transactional
    public WalletResponse getWalletByUserId(Long userId) {
        AppSettings settings = appSettingsService.getRaw();
        WalletAccount wallet = getOrCreate(userId);
        return WalletResponse.from(wallet, settings, todayTashkent());
    }

    @Transactional
    public Page<TransactionResponse> getTransactions(User user, Pageable pageable) {
        WalletAccount wallet = getOrCreate(user.getId());
        return walletTransactionRepository.findByWalletIdOrderByCreatedAtDesc(wallet.getId(), pageable)
                .map(TransactionResponse::from);
    }

    @Transactional
    public Page<StarTransactionResponse> getStarTransactions(User user, Pageable pageable) {
        WalletAccount wallet = getOrCreate(user.getId());
        return starTransactionRepository.findByWalletIdOrderByCreatedAtDesc(wallet.getId(), pageable)
                .map(StarTransactionResponse::from);
    }

    @Transactional
    public WalletResponse topUp(User user, BigDecimal amount) {
        if (amount == null || amount.compareTo(BigDecimal.ZERO) <= 0) {
            throw ApiException.badRequest("Summa noldan katta bo'lishi kerak");
        }
        if (amount.compareTo(MAX_TOPUP) > 0) {
            throw ApiException.badRequest("Bir martada ko'pi bilan " + MAX_TOPUP.toBigInteger() + " so'm to'ldirish mumkin");
        }
        AppSettings settings = appSettingsService.getRaw();
        if (!settings.isWalletEnabled()) {
            throw ApiException.badRequest("Hamyon va to'lovlar tizimi hozircha o'chirilgan");
        }
        WalletAccount wallet = getOrCreateWithLock(user);

        var payment = paymentGatewayService.charge(user.getId(), amount);
        if (!payment.approved()) {
            throw ApiException.badRequest(
                    "Onlayn to'lov tizimi (Payme / Click) hozircha ulanmagan. Hisobni to'ldirish uchun administratorga murojaat qiling.",
                    "PAYMENT_GATEWAY_UNAVAILABLE");
        }
        try {
            credit(wallet, amount, TransactionType.TOPUP, "Hamyonni to'ldirish (" + payment.providerReference() + ")");
        } catch (RuntimeException e) {
            log.error("To'lov o'tdi, lekin balansga yozilmadi — solishtirish kerak. userId={} amount={} ref={}",
                    user.getId(), amount, payment.providerReference(), e);
            throw e;
        }
        return WalletResponse.from(wallet, settings, todayTashkent());
    }

    /** Exchanges money from the user's UZS wallet into Star balance at the configured rate. */
    @Transactional
    public WalletResponse purchaseStars(User user, long starsCount) {
        if (starsCount <= 0) {
            throw ApiException.badRequest("Yulduzcha soni noldan katta bo'lishi kerak");
        }
        AppSettings settings = appSettingsService.getRaw();
        if (!settings.isWalletEnabled()) {
            throw ApiException.badRequest("Pullik hamyon tizimi hozircha o'chirilgan");
        }
        if (!settings.isStarsEnabled()) {
            throw ApiException.badRequest("Yulduzchalar tizimi vaqtincha o'chirilgan");
        }
        BigDecimal unitPrice = settings.getStarPriceUzs();
        if (unitPrice == null || unitPrice.compareTo(BigDecimal.ZERO) <= 0) {
            throw ApiException.badRequest("Yulduzcha narxi sozlanmagan");
        }

        WalletAccount wallet = getOrCreateWithLock(user);
        BigDecimal totalCost = unitPrice.multiply(BigDecimal.valueOf(starsCount));

        debit(wallet, totalCost, TransactionType.STAR_PURCHASE,
                starsCount + " ta yulduzcha xaridi");
        creditStars(wallet, starsCount, StarTransactionType.STAR_PURCHASE,
                starsCount + " ta yulduzcha xarid qilindi (" + totalCost.toBigInteger() + " so'm)");
        return WalletResponse.from(wallet, settings, todayTashkent());
    }

    /**
     * Charges a user in money (legacy path). Preserved so existing callers keep working without changes.
     */
    @Transactional
    public void charge(User user, BigDecimal amount, TransactionType type, String note) {
        WalletAccount wallet = getOrCreateWithLock(user);
        debit(wallet, amount, type, note);
    }

    /**
     * Unified dual-currency payment handler for paid platform actions (job posting, unlocking contact
     * details, future paid features). Supports paying by Stars, Money, or AUTO (prefers Stars when
     * active and sufficient, otherwise falls back to Money).
     */
    @Transactional
    public void chargePlatformAction(User user,
                                     BigDecimal moneyAmount,
                                     long starAmount,
                                     BillingPreference preference,
                                     TransactionType moneyType,
                                     StarTransactionType starType,
                                     String note) {
        AppSettings settings = appSettingsService.getRaw();
        WalletAccount wallet = getOrCreateWithLock(user);
        BillingPreference effective = preference != null ? preference : BillingPreference.AUTO;
        boolean canUseStars = settings.isStarsEnabled() && settings.isAllowStarPayment() && starAmount > 0;
        boolean canUseMoney = moneyAmount != null && moneyAmount.compareTo(BigDecimal.ZERO) > 0;

        if (effective == BillingPreference.STARS) {
            if (!canUseStars) {
                throw ApiException.badRequest("Ushbu amal uchun yulduzcha orqali to'lov faol emas");
            }
            debitStars(wallet, starAmount, starType, note);
            return;
        }
        if (effective == BillingPreference.MONEY) {
            if (!canUseMoney) {
                throw ApiException.badRequest("Ushbu amal uchun pul to'lovi sozlanmagan");
            }
            debit(wallet, moneyAmount, moneyType, note);
            return;
        }

        // AUTO: prefer Stars if available & sufficient, else Money if sufficient.
        if (canUseStars && wallet.getStarsBalance() >= starAmount) {
            debitStars(wallet, starAmount, starType, note);
            return;
        }
        if (canUseMoney && wallet.getBalance().compareTo(moneyAmount) >= 0) {
            debit(wallet, moneyAmount, moneyType, note);
            return;
        }
        if (canUseStars && canUseMoney) {
            throw ApiException.badRequest(
                    "Balans yetarli emas (" + moneyAmount.toBigInteger() + " so'm yoki " + starAmount + " ★ kerak)",
                    "INSUFFICIENT_BALANCE");
        }
        if (canUseStars) {
            throw ApiException.badRequest(
                    "Yulduzcha balansingiz yetarli emas (" + starAmount + " ★ kerak)",
                    "INSUFFICIENT_BALANCE");
        }
        if (canUseMoney) {
            throw ApiException.badRequest("Hamyonda mablag' yetarli emas", "INSUFFICIENT_BALANCE");
        }
    }

    /** Idempotent one-time welcome bonus upon completed verification/registration. */
    @Transactional
    public void awardRegistrationBonus(User user) {
        if (user == null || user.getId() == null || !user.isVerified()) return;
        AppSettings settings = appSettingsService.getRaw();
        if (!settings.isStarsEnabled() || settings.getRegistrationBonusStars() <= 0) return;

        WalletAccount wallet = getOrCreateWithLock(user);
        if (wallet.isRegistrationBonusGranted()) return;

        wallet.setRegistrationBonusGranted(true);
        creditStars(wallet, settings.getRegistrationBonusStars(), StarTransactionType.REGISTRATION_BONUS,
                "Ro'yxatdan o'tish bonusi");
    }

    /** Idempotent one-time bonus when a user passes full identity/profile verification. */
    @Transactional
    public void awardVerificationBonus(User user) {
        if (user == null || user.getId() == null) return;
        AppSettings settings = appSettingsService.getRaw();
        if (!settings.isStarsEnabled() || settings.getVerificationBonusStars() <= 0) return;

        WalletAccount wallet = getOrCreateWithLock(user);
        if (wallet.isVerificationBonusGranted()) return;

        wallet.setVerificationBonusGranted(true);
        creditStars(wallet, settings.getVerificationBonusStars(), StarTransactionType.VERIFICATION_BONUS,
                "To'liq identifikatsiyadan o'tish bonusi");
    }

    /** Rewards real chat participation up to the configured daily star cap. */
    @Transactional
    public long awardChatBonus(User user) {
        if (user == null || user.getId() == null) return 0L;
        AppSettings settings = appSettingsService.getRaw();
        if (!settings.isStarsEnabled() || settings.getChatBonusStars() <= 0) return 0L;

        WalletAccount wallet = getOrCreateWithLock(user);
        LocalDate today = todayTashkent();
        if (!today.equals(wallet.getDailyChatStarsDate())) {
            wallet.setDailyChatStarsDate(today);
            wallet.setDailyChatStarsEarned(0L);
        }

        long cap = Math.max(0L, settings.getDailyChatBonusCap());
        long remaining = cap > 0 ? cap - wallet.getDailyChatStarsEarned() : settings.getChatBonusStars();
        if (remaining <= 0) return 0L;

        long reward = Math.min(settings.getChatBonusStars(), remaining);
        wallet.setDailyChatStarsEarned(wallet.getDailyChatStarsEarned() + reward);
        creditStars(wallet, reward, StarTransactionType.CHAT_BONUS, "Chatdan foydalanganlik uchun bonus");
        return reward;
    }

    /** Rewards active platform usage once per Tashkent calendar day. */
    @Transactional
    public long recordDailyActivityBonus(User user) {
        if (user == null || user.getId() == null || !user.isVerified()) return 0L;
        AppSettings settings = appSettingsService.getRaw();
        if (!settings.isStarsEnabled() || settings.getDailyActivityBonusStars() <= 0) return 0L;

        WalletAccount wallet = getOrCreateWithLock(user);
        LocalDate today = todayTashkent();
        if (today.equals(wallet.getDailyActivityStarsDate())) return 0L;

        wallet.setDailyActivityStarsDate(today);
        creditStars(wallet, settings.getDailyActivityBonusStars(), StarTransactionType.ACTIVITY_BONUS,
                "Platformadan kunlik foydalanish bonusi");
        return settings.getDailyActivityBonusStars();
    }

    @Transactional
    public WalletResponse adminAdjust(Long targetUserId, BigDecimal amount, String note) {
        if (amount.compareTo(BigDecimal.ZERO) == 0) {
            throw ApiException.badRequest("Summa nolga teng bo'lishi mumkin emas");
        }
        User targetUser = userRepository.findById(targetUserId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        AppSettings settings = appSettingsService.getRaw();
        WalletAccount wallet = getOrCreateWithLock(targetUser);

        if (amount.compareTo(BigDecimal.ZERO) > 0) {
            credit(wallet, amount, TransactionType.ADMIN_CREDIT, note);
        } else {
            debit(wallet, amount.abs(), TransactionType.ADMIN_DEBIT, note);
        }
        return WalletResponse.from(wallet, settings, todayTashkent());
    }

    @Transactional
    public WalletResponse adminAdjustStars(Long targetUserId, long amount, String note) {
        if (amount == 0L) {
            throw ApiException.badRequest("Yulduzcha miqdori nolga teng bo'lishi mumkin emas");
        }
        User targetUser = userRepository.findById(targetUserId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        AppSettings settings = appSettingsService.getRaw();
        WalletAccount wallet = getOrCreateWithLock(targetUser);

        if (amount > 0) {
            creditStars(wallet, amount, StarTransactionType.ADMIN_CREDIT, note);
        } else {
            debitStars(wallet, Math.abs(amount), StarTransactionType.ADMIN_DEBIT, note);
        }
        return WalletResponse.from(wallet, settings, todayTashkent());
    }

    @Transactional(readOnly = true)
    public Page<AdminTransactionResponse> adminListTransactions(TransactionType type, String search, Pageable pageable) {
        Page<WalletTransaction> page = walletTransactionRepository.searchForAdmin(type, search, pageable);
        List<User> users = page.getContent().stream().map(tx -> tx.getWallet().getUser()).toList();
        Map<Long, String> names = resolveFullNames(users);
        return page.map(tx -> AdminTransactionResponse.from(tx, names.get(tx.getWallet().getUser().getId())));
    }

    @Transactional(readOnly = true)
    public Page<AdminStarTransactionResponse> adminListStarTransactions(StarTransactionType type, String search, Pageable pageable) {
        Page<StarTransaction> page = starTransactionRepository.searchForAdmin(type, search, pageable);
        List<User> users = page.getContent().stream().map(tx -> tx.getWallet().getUser()).toList();
        Map<Long, String> names = resolveFullNames(users);
        return page.map(tx -> AdminStarTransactionResponse.from(tx, names.get(tx.getWallet().getUser().getId())));
    }

    private void grantEligibleBonuses(User user, WalletAccount wallet, AppSettings settings) {
        if (!settings.isStarsEnabled() || !user.isVerified()) return;

        if (!wallet.isRegistrationBonusGranted() && settings.getRegistrationBonusStars() > 0) {
            wallet.setRegistrationBonusGranted(true);
            creditStars(wallet, settings.getRegistrationBonusStars(), StarTransactionType.REGISTRATION_BONUS,
                    "Ro'yxatdan o'tish bonusi");
        }
        if (!wallet.isVerificationBonusGranted() && settings.getVerificationBonusStars() > 0) {
            boolean fullyVerified = workerProfileRepository.findByUserId(user.getId())
                    .map(WorkerProfile::isVerified)
                    .orElse(false)
                    || employerProfileRepository.findByUserId(user.getId())
                    .map(p -> p.isVerified())
                    .orElse(false);
            if (fullyVerified) {
                wallet.setVerificationBonusGranted(true);
                creditStars(wallet, settings.getVerificationBonusStars(), StarTransactionType.VERIFICATION_BONUS,
                        "To'liq identifikatsiyadan o'tish bonusi");
            }
        }
        LocalDate today = todayTashkent();
        if (!today.equals(wallet.getDailyActivityStarsDate()) && settings.getDailyActivityBonusStars() > 0) {
            wallet.setDailyActivityStarsDate(today);
            creditStars(wallet, settings.getDailyActivityBonusStars(), StarTransactionType.ACTIVITY_BONUS,
                    "Platformadan kunlik foydalanish bonusi");
        }
    }

    private Map<Long, String> resolveFullNames(List<User> users) {
        Map<Role, List<Long>> idsByRole = users.stream()
                .distinct()
                .filter(u -> u.getRole() == Role.WORKER || u.getRole() == Role.EMPLOYER)
                .collect(Collectors.groupingBy(User::getRole,
                        Collectors.mapping(User::getId, Collectors.toList())));

        Map<Long, String> names = new HashMap<>();
        List<Long> workerIds = idsByRole.getOrDefault(Role.WORKER, List.of());
        if (!workerIds.isEmpty()) {
            workerProfileRepository.findByUserIdIn(workerIds).forEach(p ->
                    names.put(p.getUser().getId(), p.getFirstName() + " " + p.getLastName()));
        }
        List<Long> employerIds = idsByRole.getOrDefault(Role.EMPLOYER, List.of());
        if (!employerIds.isEmpty()) {
            employerProfileRepository.findByUserIdIn(employerIds).forEach(p ->
                    names.put(p.getUser().getId(), p.getFirstName() + " " + p.getLastName()));
        }
        return names;
    }

    private WalletAccount getOrCreate(Long userId) {
        return walletAccountRepository.findByUserId(userId)
                .orElseGet(() -> {
                    User user = userRepository.findById(userId)
                            .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
                    try {
                        return walletAccountRepository.save(new WalletAccount(user));
                    } catch (org.springframework.dao.DataIntegrityViolationException e) {
                        return walletAccountRepository.findByUserId(userId).orElseThrow(() -> e);
                    }
                });
    }

    private WalletAccount getOrCreateWithLock(User user) {
        return walletAccountRepository.findWithLockByUserId(user.getId())
                .orElseGet(() -> {
                    try {
                        return walletAccountRepository.save(new WalletAccount(user));
                    } catch (org.springframework.dao.DataIntegrityViolationException e) {
                        return walletAccountRepository.findWithLockByUserId(user.getId()).orElseThrow(() -> e);
                    }
                });
    }

    private void credit(WalletAccount wallet, BigDecimal amount, TransactionType type, String note) {
        wallet.setBalance(wallet.getBalance().add(amount));
        walletTransactionRepository.save(new WalletTransaction(wallet, type, amount, wallet.getBalance(), note));
    }

    private void debit(WalletAccount wallet, BigDecimal amount, TransactionType type, String note) {
        if (wallet.getBalance().compareTo(amount) < 0) {
            throw ApiException.badRequest("Hamyonda mablag' yetarli emas", "INSUFFICIENT_BALANCE");
        }
        wallet.setBalance(wallet.getBalance().subtract(amount));
        walletTransactionRepository.save(new WalletTransaction(wallet, type, amount.negate(), wallet.getBalance(), note));
    }

    private void creditStars(WalletAccount wallet, long stars, StarTransactionType type, String note) {
        wallet.setStarsBalance(wallet.getStarsBalance() + stars);
        starTransactionRepository.save(new StarTransaction(wallet, type, stars, wallet.getStarsBalance(), note));
    }

    private void debitStars(WalletAccount wallet, long stars, StarTransactionType type, String note) {
        if (wallet.getStarsBalance() < stars) {
            throw ApiException.badRequest("Yulduzcha balansingiz yetarli emas (" + stars + " ★ kerak)", "INSUFFICIENT_BALANCE");
        }
        wallet.setStarsBalance(wallet.getStarsBalance() - stars);
        starTransactionRepository.save(new StarTransaction(wallet, type, -stars, wallet.getStarsBalance(), note));
    }

    private LocalDate todayTashkent() {
        return LocalDate.now(TASHKENT);
    }
}
