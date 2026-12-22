package uz.ishchi.app.user;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import uz.ishchi.app.common.Role;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

public interface UserRepository extends JpaRepository<User, Long> {

    Optional<User> findByPhone(String phone);

    Optional<User> findByUsernameIgnoreCase(String username);

    boolean existsByUsernameIgnoreCaseAndIdNot(String username, Long id);

    List<User> findByPhoneInAndActiveTrue(java.util.Collection<String> phones);

    /** Removes the user row directly, bypassing the persistence context. Everything that hangs
     *  off a user (profiles, jobs and their images/unlocks/applications, ratings, reports, saved
     *  searches, wallet, tokens) is cleaned up by the database's ON DELETE CASCADE rules, so
     *  loading and removing entities here would only leave stale managed profiles behind for
     *  Hibernate to trip over at flush. */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("delete from User u where u.id = :id")
    int deleteUserById(@Param("id") Long id);

    Optional<User> findByTelegramLinkToken(String telegramLinkToken);

    boolean existsByPhone(String phone);

    Page<User> findByRole(uz.ishchi.app.common.Role role, Pageable pageable);

    List<User> findByRole(uz.ishchi.app.common.Role role, org.springframework.data.domain.Sort sort);

    long countByRole(uz.ishchi.app.common.Role role);

    long countByRoleAndActiveTrue(uz.ishchi.app.common.Role role);

    long countByCreatedAtAfter(Instant instant);

    long countByCreatedAtBetween(Instant from, Instant to);

    long countByRoleAndCreatedAtAfter(Role role, Instant instant);

    long countByRoleAndCreatedAtBetween(Role role, Instant from, Instant to);

    @Query(value = """
            select cast((created_at at time zone 'Asia/Tashkent') as date) as day_date, count(*) as cnt
              from users
             where created_at >= :since
             group by day_date
             order by day_date
            """, nativeQuery = true)
    List<Object[]> countNewUsersGroupedByDay(@Param("since") Instant since);

    @Query("select distinct u.telegramChatId from User u where u.telegramChatId is not null and u.active = true")
    List<Long> findAllActiveTelegramChatIds();

    @Query("select distinct u.telegramChatId from User u where u.telegramChatId is not null and u.active = true and u.role = :role")
    List<Long> findTelegramChatIdsByRole(@Param("role") Role role);

    @Query("select distinct u.telegramChatId from User u join WorkerProfile wp on wp.user = u " +
            "where u.telegramChatId is not null and u.active = true and u.role = 'WORKER' and wp.region.id = :regionId")
    List<Long> findWorkerTelegramChatIdsByRegion(@Param("regionId") Long regionId);

    @Query("select distinct u.telegramChatId from User u join EmployerProfile ep on ep.user = u " +
            "where u.telegramChatId is not null and u.active = true and u.role = 'EMPLOYER' and ep.region.id = :regionId")
    List<Long> findEmployerTelegramChatIdsByRegion(@Param("regionId") Long regionId);

    Optional<User> findByTelegramChatId(Long telegramChatId);

    long countByTelegramChatIdIsNotNull();

    long countByActiveFalse();

    /** Admin search — matches phone (contains) or the linked worker/employer profile's
     *  full name (contains, case-insensitive). Role and search are both optional filters. */
    @Query(value = """
            select u from User u
            left join WorkerProfile wp on wp.user = u
            left join EmployerProfile ep on ep.user = u
            where (:role is null or u.role = :role)
            and (:active is null or u.active = :active)
            and (:verified is null or u.verified = :verified)
            and (:search is null or :search = ''
                 or lower(u.phone) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(wp.firstName, ''), ' '), coalesce(wp.lastName, ''))) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(ep.firstName, ''), ' '), coalesce(ep.lastName, ''))) like lower(concat('%', :search, '%')))
            """,
            countQuery = """
            select count(u) from User u
            left join WorkerProfile wp on wp.user = u
            left join EmployerProfile ep on ep.user = u
            where (:role is null or u.role = :role)
            and (:active is null or u.active = :active)
            and (:verified is null or u.verified = :verified)
            and (:search is null or :search = ''
                 or lower(u.phone) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(wp.firstName, ''), ' '), coalesce(wp.lastName, ''))) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(ep.firstName, ''), ' '), coalesce(ep.lastName, ''))) like lower(concat('%', :search, '%')))
            """)
    Page<User> search(@Param("role") Role role, @Param("active") Boolean active, @Param("verified") Boolean verified,
                       @Param("search") String search, Pageable pageable);

    /** Extended admin user search adding optional KYC verification & region filters plus ID lookup. */
    @Query(value = """
            select u from User u
            left join WorkerProfile wp on wp.user = u
            left join EmployerProfile ep on ep.user = u
            where (:role is null or u.role = :role)
            and (:active is null or u.active = :active)
            and (:verified is null or u.verified = :verified)
            and (:workerVerified is null or (wp.id is not null and wp.verified = :workerVerified))
            and (:regionId is null or wp.region.id = :regionId or ep.region.id = :regionId)
            and (:search is null or :search = ''
                 or cast(u.id as string) = :search
                 or lower(u.phone) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(wp.firstName, ''), ' '), coalesce(wp.lastName, ''))) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(ep.firstName, ''), ' '), coalesce(ep.lastName, ''))) like lower(concat('%', :search, '%')))
            """,
            countQuery = """
            select count(u) from User u
            left join WorkerProfile wp on wp.user = u
            left join EmployerProfile ep on ep.user = u
            where (:role is null or u.role = :role)
            and (:active is null or u.active = :active)
            and (:verified is null or u.verified = :verified)
            and (:workerVerified is null or (wp.id is not null and wp.verified = :workerVerified))
            and (:regionId is null or wp.region.id = :regionId or ep.region.id = :regionId)
            and (:search is null or :search = ''
                 or cast(u.id as string) = :search
                 or lower(u.phone) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(wp.firstName, ''), ' '), coalesce(wp.lastName, ''))) like lower(concat('%', :search, '%'))
                 or lower(concat(concat(coalesce(ep.firstName, ''), ' '), coalesce(ep.lastName, ''))) like lower(concat('%', :search, '%')))
            """)
    Page<User> searchFiltered(@Param("role") Role role,
                              @Param("active") Boolean active,
                              @Param("verified") Boolean verified,
                              @Param("workerVerified") Boolean workerVerified,
                              @Param("regionId") Long regionId,
                              @Param("search") String search,
                              Pageable pageable);
}
