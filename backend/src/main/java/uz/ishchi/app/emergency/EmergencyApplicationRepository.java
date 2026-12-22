package uz.ishchi.app.emergency;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.Optional;

@Repository
public interface EmergencyApplicationRepository extends JpaRepository<EmergencyApplication, Long> {

    Optional<EmergencyApplication> findTopByWorkerIdOrderByCreatedAtDesc(Long workerId);

    Page<EmergencyApplication> findByStatusOrderByCreatedAtDesc(EmergencyApplicationStatus status, Pageable pageable);

    Page<EmergencyApplication> findAllByOrderByCreatedAtDesc(Pageable pageable);

    @Query(value = """
            select a from EmergencyApplication a
            left join a.worker w
            where (:status is null or a.status = :status)
              and (:category is null or :category = '' or lower(a.category) = lower(:category))
              and (:search is null or :search = ''
                   or lower(a.fullName) like lower(concat('%', :search, '%'))
                   or lower(a.phone) like lower(concat('%', :search, '%'))
                   or lower(a.category) like lower(concat('%', :search, '%'))
                   or lower(coalesce(a.passportData, '')) like lower(concat('%', :search, '%'))
                   or lower(concat(concat(coalesce(w.firstName, ''), ' '), coalesce(w.lastName, ''))) like lower(concat('%', :search, '%'))
                   or cast(a.id as string) = :search)
            order by a.createdAt desc
            """,
            countQuery = """
            select count(a) from EmergencyApplication a
            left join a.worker w
            where (:status is null or a.status = :status)
              and (:category is null or :category = '' or lower(a.category) = lower(:category))
              and (:search is null or :search = ''
                   or lower(a.fullName) like lower(concat('%', :search, '%'))
                   or lower(a.phone) like lower(concat('%', :search, '%'))
                   or lower(a.category) like lower(concat('%', :search, '%'))
                   or lower(coalesce(a.passportData, '')) like lower(concat('%', :search, '%'))
                   or lower(concat(concat(coalesce(w.firstName, ''), ' '), coalesce(w.lastName, ''))) like lower(concat('%', :search, '%'))
                   or cast(a.id as string) = :search)
            """)
    Page<EmergencyApplication> searchForAdmin(
            @Param("status") EmergencyApplicationStatus status,
            @Param("category") String category,
            @Param("search") String search,
            Pageable pageable);

    long countByStatus(EmergencyApplicationStatus status);

    @Query("select count(w) from WorkerProfile w where w.emergency = true")
    long countApprovedSpecialists();
}
