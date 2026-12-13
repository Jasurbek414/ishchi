package uz.ishchi.app.chat;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;
import org.hibernate.annotations.CreationTimestamp;
import uz.ishchi.app.job.Job;
import uz.ishchi.app.user.User;

import java.time.Instant;

@Entity
@Table(name = "chat_threads")
@Getter
@Setter
@NoArgsConstructor
public class ChatThread {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user1_id", nullable = false)
    private User user1;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user2_id", nullable = false)
    private User user2;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "job_id")
    private Job job;

    @Column(name = "order_title", length = 200)
    private String orderTitle;

    @Column(nullable = false, length = 20)
    private String category = "SERVICES";

    @Column(name = "user1_archived", nullable = false)
    private boolean user1Archived = false;

    @Column(name = "user2_archived", nullable = false)
    private boolean user2Archived = false;

    @Column(name = "last_message_at", nullable = false)
    private Instant lastMessageAt = Instant.now();

    @CreationTimestamp
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    public boolean involves(Long userId) {
        return userId != null && (user1.getId().equals(userId) || user2.getId().equals(userId));
    }

    public User peerOf(Long userId) {
        return user1.getId().equals(userId) ? user2 : user1;
    }

    public boolean isArchivedFor(Long userId) {
        return user1.getId().equals(userId) ? user1Archived : user2Archived;
    }

    public void setArchivedFor(Long userId, boolean archived) {
        if (user1.getId().equals(userId)) {
            this.user1Archived = archived;
        } else if (user2.getId().equals(userId)) {
            this.user2Archived = archived;
        }
    }
}
