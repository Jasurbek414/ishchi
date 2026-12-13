package uz.ishchi.app.wallet;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

public interface StarTransactionRepository extends JpaRepository<StarTransaction, Long> {
    Page<StarTransaction> findByWalletIdOrderByCreatedAtDesc(Long walletId, Pageable pageable);
}
