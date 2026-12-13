package uz.ishchi.app.wallet.dto;

import uz.ishchi.app.wallet.StarTransaction;
import uz.ishchi.app.wallet.StarTransactionType;

import java.time.Instant;

public record StarTransactionResponse(
        Long id,
        StarTransactionType type,
        long amount,
        long balanceAfter,
        String note,
        Instant createdAt
) {
    public static StarTransactionResponse from(StarTransaction tx) {
        return new StarTransactionResponse(
                tx.getId(),
                tx.getType(),
                tx.getAmount(),
                tx.getBalanceAfter(),
                tx.getNote(),
                tx.getCreatedAt()
        );
    }
}
