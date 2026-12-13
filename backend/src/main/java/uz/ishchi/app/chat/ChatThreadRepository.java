package uz.ishchi.app.chat;

import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface ChatThreadRepository extends JpaRepository<ChatThread, Long> {

    @EntityGraph(attributePaths = {"user1", "user2", "job"})
    @Query("select t from ChatThread t where (t.user1.id = :u1 and t.user2.id = :u2)")
    Optional<ChatThread> findByPair(@Param("u1") Long minUserId, @Param("u2") Long maxUserId);

    @EntityGraph(attributePaths = {"user1", "user2", "job"})
    @Query("select t from ChatThread t where t.user1.id = :userId or t.user2.id = :userId order by t.lastMessageAt desc")
    List<ChatThread> findAllForUser(@Param("userId") Long userId);

    @EntityGraph(attributePaths = {"user1", "user2", "job"})
    Optional<ChatThread> findWithUsersById(Long id);

    @Query("""
            select distinct case when t.user1.id = :userId then t.user2.id else t.user1.id end
            from ChatThread t
            where t.user1.id = :userId or t.user2.id = :userId
            """)
    List<Long> findPeerIdsForUser(@Param("userId") Long userId);
}
