package uz.ishchi.app.chat;

import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface ChatMessageRepository extends JpaRepository<ChatMessage, Long> {

    @EntityGraph(attributePaths = {"sender", "replyTo", "replyTo.sender"})
    @Query("select m from ChatMessage m where m.thread.id = :threadId order by m.createdAt asc, m.id asc")
    List<ChatMessage> findByThreadOrderByCreatedAsc(@Param("threadId") Long threadId, Pageable pageable);

    @EntityGraph(attributePaths = {"sender", "replyTo", "replyTo.sender"})
    @Query("select m from ChatMessage m where m.thread.id = :threadId order by m.createdAt desc, m.id desc")
    List<ChatMessage> findByThreadOrderByCreatedDesc(@Param("threadId") Long threadId, Pageable pageable);

    Optional<ChatMessage> findTopByThreadIdOrderByCreatedAtDescIdDesc(Long threadId);

    long countByThreadIdAndSenderIdNotAndReadFalseAndDeletedFalse(Long threadId, Long userId);

    @Query("select count(m) from ChatMessage m where (m.thread.user1.id = :userId or m.thread.user2.id = :userId) " +
            "and m.sender.id <> :userId and m.read = false and m.deleted = false " +
            "and ((m.thread.user1.id = :userId and m.thread.user1Archived = false) " +
            "or (m.thread.user2.id = :userId and m.thread.user2Archived = false))")
    long countTotalUnreadForUser(@Param("userId") Long userId);

    @Modifying
    @Query("update ChatMessage m set m.read = true where m.thread.id = :threadId and m.sender.id <> :userId and m.read = false")
    int markThreadMessagesRead(@Param("threadId") Long threadId, @Param("userId") Long userId);

    @Modifying
    @Query("update ChatMessage m set m.read = true where (m.thread.user1.id = :userId or m.thread.user2.id = :userId) " +
            "and m.sender.id <> :userId and m.read = false")
    int markAllMessagesReadForUser(@Param("userId") Long userId);
}
