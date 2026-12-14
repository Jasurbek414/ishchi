package uz.ishchi.app.kyc;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;

public interface KycVerificationRepository extends JpaRepository<KycVerification, Long> {

    Optional<KycVerification> findByUserId(Long userId);

    long countByStatus(KycStatus status);

    @Query(value = """
            select k from KycVerification k
            join fetch k.user u
            where (:status is null or k.status = :status)
              and (:search = '' or lower(k.fullName) like lower(concat('%', :search, '%'))
                   or lower(u.phone) like lower(concat('%', :search, '%'))
                   or lower(coalesce(k.documentNumber, '')) like lower(concat('%', :search, '%'))
                   or cast(u.id as string) = :search)
            order by k.submittedAt desc
            """,
            countQuery = """
            select count(k) from KycVerification k
            join k.user u
            where (:status is null or k.status = :status)
              and (:search = '' or lower(k.fullName) like lower(concat('%', :search, '%'))
                   or lower(u.phone) like lower(concat('%', :search, '%'))
                   or lower(coalesce(k.documentNumber, '')) like lower(concat('%', :search, '%'))
                   or cast(u.id as string) = :search)
            """)
    Page<KycVerification> searchSubmissions(@Param("status") KycStatus status,
                                            @Param("search") String search,
                                            Pageable pageable);
}
