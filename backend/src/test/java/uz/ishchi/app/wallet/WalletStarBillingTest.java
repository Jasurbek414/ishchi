package uz.ishchi.app.wallet;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.test.util.ReflectionTestUtils;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.TransactionType;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.settings.AppSettings;
import uz.ishchi.app.settings.AppSettingsService;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;

import java.math.BigDecimal;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class WalletStarBillingTest {

    @Mock private WalletAccountRepository walletAccountRepository;
    @Mock private WalletTransactionRepository walletTransactionRepository;
    @Mock private StarTransactionRepository starTransactionRepository;
    @Mock private UserRepository userRepository;
    @Mock private PaymentGatewayService paymentGatewayService;
    @Mock private WorkerProfileRepository workerProfileRepository;
    @Mock private EmployerProfileRepository employerProfileRepository;
    @Mock private AppSettingsService appSettingsService;

    private WalletService walletService;
    private User user;
    private WalletAccount wallet;
    private AppSettings settings;

    @BeforeEach
    void setUp() {
        walletService = new WalletService(
                walletAccountRepository,
                walletTransactionRepository,
                starTransactionRepository,
                userRepository,
                paymentGatewayService,
                workerProfileRepository,
                employerProfileRepository,
                appSettingsService
        );

        user = new User("+998901234567", "hash", Role.WORKER);
        ReflectionTestUtils.setField(user, "id", 42L);
        user.setVerified(true);

        wallet = new WalletAccount(user);
        ReflectionTestUtils.setField(wallet, "id", 100L);

        settings = new AppSettings();
        settings.setWalletEnabled(true);
        settings.setStarsEnabled(true);
        settings.setStarPriceUzs(new BigDecimal("100.00"));
        settings.setRegistrationBonusStars(50L);
        settings.setVerificationBonusStars(100L);
        settings.setChatBonusStars(2L);
        settings.setDailyChatBonusCap(4L);
        settings.setDailyActivityBonusStars(5L);
        settings.setAllowStarPayment(true);

        when(appSettingsService.getRaw()).thenReturn(settings);
        when(walletAccountRepository.findWithLockByUserId(42L)).thenReturn(Optional.of(wallet));
        when(starTransactionRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
        when(walletTransactionRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));
    }

    @Test
    void registrationBonusIsGrantedOnceEvenWhenCalledTwice() {
        walletService.awardRegistrationBonus(user);
        walletService.awardRegistrationBonus(user);

        assertThat(wallet.getStarsBalance()).isEqualTo(50L);
        assertThat(wallet.isRegistrationBonusGranted()).isTrue();
        verify(starTransactionRepository, times(1)).save(any());
    }

    @Test
    void verificationBonusIsGrantedOnceUponFullIdentification() {
        walletService.awardVerificationBonus(user);
        walletService.awardVerificationBonus(user);

        assertThat(wallet.getStarsBalance()).isEqualTo(100L);
        assertThat(wallet.isVerificationBonusGranted()).isTrue();
        verify(starTransactionRepository, times(1)).save(any());
    }

    @Test
    void chatBonusRespectsDailyCapAndDailyActivityGrantsOncePerDay() {
        long r1 = walletService.awardChatBonus(user);
        long r2 = walletService.awardChatBonus(user);
        long r3 = walletService.awardChatBonus(user);
        long act1 = walletService.recordDailyActivityBonus(user);
        long act2 = walletService.recordDailyActivityBonus(user);

        assertThat(r1).isEqualTo(2L);
        assertThat(r2).isEqualTo(2L);
        assertThat(r3).isEqualTo(0L);
        assertThat(act1).isEqualTo(5L);
        assertThat(act2).isEqualTo(0L);
        assertThat(wallet.getStarsBalance()).isEqualTo(9L);
    }

    @Test
    void purchaseStarsExchangesMoneyForStarsAtomically() {
        wallet.setBalance(new BigDecimal("5000.00"));

        var res = walletService.purchaseStars(user, 30L);

        assertThat(res.balance()).isEqualByComparingTo("2000.00");
        assertThat(res.starsBalance()).isEqualTo(30L);
        assertThatThrownBy(() -> walletService.purchaseStars(user, 25L))
                .isInstanceOf(ApiException.class)
                .hasFieldOrPropertyWithValue("code", "INSUFFICIENT_BALANCE");
    }

    @Test
    void dualBillingSupportsStarsFirstAutoFallbackAndMoneyPreference() {
        wallet.setStarsBalance(10L);
        wallet.setBalance(new BigDecimal("1000.00"));

        // AUTO uses Stars first (10 -> 5)
        walletService.chargePlatformAction(
                user, new BigDecimal("500.00"), 5L, BillingPreference.AUTO,
                TransactionType.JOB_VIEW_FEE, StarTransactionType.JOB_VIEW_FEE, "unlock 1");
        assertThat(wallet.getStarsBalance()).isEqualTo(5L);
        assertThat(wallet.getBalance()).isEqualByComparingTo("1000.00");

        // Explicit MONEY debits money (1000 -> 500)
        walletService.chargePlatformAction(
                user, new BigDecimal("500.00"), 5L, BillingPreference.MONEY,
                TransactionType.JOB_VIEW_FEE, StarTransactionType.JOB_VIEW_FEE, "unlock 2");
        assertThat(wallet.getStarsBalance()).isEqualTo(5L);
        assertThat(wallet.getBalance()).isEqualByComparingTo("500.00");

        // Insufficient Stars throws INSUFFICIENT_BALANCE
        assertThatThrownBy(() -> walletService.chargePlatformAction(
                user, new BigDecimal("500.00"), 10L, BillingPreference.STARS,
                TransactionType.JOB_VIEW_FEE, StarTransactionType.JOB_VIEW_FEE, "unlock 3"))
                .isInstanceOf(ApiException.class)
                .hasFieldOrPropertyWithValue("code", "INSUFFICIENT_BALANCE");
    }

    @Test
    void defaultPaymentGatewayRejectsSelfTopUpAndPreservesBalance() {
        var realGuard = new MockPaymentGatewayService(false);
        var strictWalletService = new WalletService(
                walletAccountRepository,
                walletTransactionRepository,
                starTransactionRepository,
                userRepository,
                realGuard,
                workerProfileRepository,
                employerProfileRepository,
                appSettingsService
        );

        assertThat(realGuard.charge(42L, new BigDecimal("500000")).approved()).isFalse();
        assertThatThrownBy(() -> strictWalletService.topUp(user, new BigDecimal("500000")))
                .isInstanceOf(ApiException.class)
                .hasFieldOrPropertyWithValue("code", "PAYMENT_GATEWAY_UNAVAILABLE");
        assertThat(wallet.getBalance()).isEqualByComparingTo("0.00");
    }

    @Test
    void topUpAndStarPurchaseRejectWhenWalletDisabled() {
        settings.setWalletEnabled(false);

        assertThatThrownBy(() -> walletService.topUp(user, new BigDecimal("100000")))
                .isInstanceOf(ApiException.class);
        assertThatThrownBy(() -> walletService.purchaseStars(user, 10L))
                .isInstanceOf(ApiException.class);
    }
}
