package uz.ishchi.app.wallet.dto;

import uz.ishchi.app.common.Role;
import uz.ishchi.app.wallet.StarTransaction;
import uz.ishchi.app.wallet.StarTransactionType;

import java.time.Instant;

public record AdminStarTransactionResponse(
        Long id,
        StarTransactionType type,
        long amount,
        long balanceAfter,
        String note,
        Instant createdAt,
        Long userId,
        String userPhone,
        String userFullName,
        Role userRole
) {
    public static AdminStarTransactionResponse from(StarTransaction tx, String userFullName) {
        var user = tx.getWallet().getUser();
        return new AdminStarTransactionResponse(
                tx.getId(), tx.getType(), tx.getAmount(), tx.getBalanceAfter(), tx.getNote(), tx.getCreatedAt(),
                user.getId(), user.getPhone(), userFullName, user.getRole()
        );
    }
}
