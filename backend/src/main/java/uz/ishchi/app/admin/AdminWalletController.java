package uz.ishchi.app.admin;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import uz.ishchi.app.common.TransactionType;
import uz.ishchi.app.common.dto.PageResponse;
import uz.ishchi.app.wallet.StarTransactionType;
import uz.ishchi.app.wallet.WalletService;
import uz.ishchi.app.wallet.dto.AdminAdjustRequest;
import uz.ishchi.app.wallet.dto.AdminAdjustStarsRequest;
import uz.ishchi.app.wallet.dto.AdminStarTransactionResponse;
import uz.ishchi.app.wallet.dto.AdminTransactionResponse;
import uz.ishchi.app.wallet.dto.WalletResponse;

@RestController
@RequestMapping("/api/admin/wallets")
@RequiredArgsConstructor
@PreAuthorize("hasRole('ADMIN')")
public class AdminWalletController {

    private final WalletService walletService;

    @GetMapping("/transactions")
    public PageResponse<AdminTransactionResponse> listTransactions(
            @RequestParam(required = false) TransactionType type,
            @RequestParam(required = false) String search,
            Pageable pageable) {
        return PageResponse.of(walletService.adminListTransactions(type, search, pageable));
    }

    @GetMapping("/star-transactions")
    public PageResponse<AdminStarTransactionResponse> listStarTransactions(
            @RequestParam(required = false) StarTransactionType type,
            @RequestParam(required = false) String search,
            Pageable pageable) {
        return PageResponse.of(walletService.adminListStarTransactions(type, search, pageable));
    }

    @GetMapping("/{userId}")
    public WalletResponse getWallet(@PathVariable Long userId) {
        return walletService.getWalletByUserId(userId);
    }

    @PostMapping("/{userId}/adjust")
    public WalletResponse adjust(@PathVariable Long userId, @Valid @RequestBody AdminAdjustRequest request) {
        return walletService.adminAdjust(userId, request.amount(), request.note());
    }

    @PostMapping("/{userId}/adjust-stars")
    public WalletResponse adjustStars(@PathVariable Long userId, @Valid @RequestBody AdminAdjustStarsRequest request) {
        return walletService.adminAdjustStars(userId, request.amount(), request.note());
    }
}
