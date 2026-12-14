package uz.ishchi.app.wallet;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.math.BigDecimal;
import java.util.UUID;

/**
 * Payment gateway guard: when no real Payme/Click merchant integration is active
 * ({@code app.wallet.mock-topup-enabled=false}, the default), charges are rejected so users
 * cannot self-credit arbitrary balances.
 */
@Service
public class MockPaymentGatewayService implements PaymentGatewayService {

    private final boolean mockTopupEnabled;

    public MockPaymentGatewayService(
            @Value("${app.wallet.mock-topup-enabled:false}") boolean mockTopupEnabled) {
        this.mockTopupEnabled = mockTopupEnabled;
    }

    @Override
    public PaymentResult charge(Long userId, BigDecimal amount) {
        if (!mockTopupEnabled) {
            return new PaymentResult(false, "PAYMENT_GATEWAY_UNAVAILABLE");
        }
        return new PaymentResult(true, "MOCK-" + UUID.randomUUID());
    }
}
