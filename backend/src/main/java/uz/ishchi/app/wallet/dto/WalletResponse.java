package uz.ishchi.app.wallet.dto;

import uz.ishchi.app.settings.AppSettings;
import uz.ishchi.app.wallet.WalletAccount;

import java.math.BigDecimal;
import java.time.LocalDate;

public record WalletResponse(
        Long id,
        BigDecimal balance,
        long starsBalance,
        BigDecimal starPriceUzs,
        boolean starsEnabled,
        boolean allowStarPayment,
        boolean registrationBonusGranted,
        boolean verificationBonusGranted,
        long registrationBonusStars,
        long verificationBonusStars,
        long chatBonusStars,
        long dailyChatBonusCap,
        long dailyChatStarsToday,
        long dailyActivityBonusStars,
        boolean dailyActivityClaimedToday,
        long jobPostingFeeStars,
        long jobViewFeeStars
) {
    public static WalletResponse from(WalletAccount wallet) {
        return new WalletResponse(
                wallet.getId(),
                wallet.getBalance(),
                wallet.getStarsBalance(),
                new BigDecimal("100.00"),
                true,
                true,
                wallet.isRegistrationBonusGranted(),
                wallet.isVerificationBonusGranted(),
                50L,
                100L,
                2L,
                20L,
                0L,
                5L,
                false,
                20L,
                5L
        );
    }

    public static WalletResponse from(WalletAccount wallet, AppSettings settings, LocalDate today) {
        long chatToday = today.equals(wallet.getDailyChatStarsDate()) ? wallet.getDailyChatStarsEarned() : 0L;
        boolean activityToday = today.equals(wallet.getDailyActivityStarsDate());
        return new WalletResponse(
                wallet.getId(),
                wallet.getBalance(),
                wallet.getStarsBalance(),
                settings.getStarPriceUzs(),
                settings.isStarsEnabled(),
                settings.isAllowStarPayment(),
                wallet.isRegistrationBonusGranted(),
                wallet.isVerificationBonusGranted(),
                settings.getRegistrationBonusStars(),
                settings.getVerificationBonusStars(),
                settings.getChatBonusStars(),
                settings.getDailyChatBonusCap(),
                chatToday,
                settings.getDailyActivityBonusStars(),
                activityToday,
                settings.getJobPostingFeeStars(),
                settings.getJobViewFeeStars()
        );
    }
}
