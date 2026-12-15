package uz.ishchi.app.chat;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.data.domain.Pageable;
import org.springframework.test.util.ReflectionTestUtils;
import uz.ishchi.app.chat.ws.ChatPresenceService;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.notification.NotificationService;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.WalletService;

import java.time.Instant;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class ChatNotificationSyncTest {

    @Mock private ChatThreadRepository threadRepository;
    @Mock private ChatMessageRepository messageRepository;
    @Mock private UserRepository userRepository;
    @Mock private WorkerProfileRepository workerProfileRepository;
    @Mock private EmployerProfileRepository employerProfileRepository;
    @Mock private JobRepository jobRepository;
    @Mock private FileStorageService fileStorageService;
    @Mock private NotificationService notificationService;
    @Mock private WalletService walletService;
    @Mock private ChatPresenceService chatPresenceService;

    private ChatService chatService;
    private User me;
    private User peer;
    private ChatThread thread;

    @BeforeEach
    void setUp() {
        chatService = new ChatService(
                threadRepository, messageRepository, userRepository,
                workerProfileRepository, employerProfileRepository,
                jobRepository, fileStorageService, notificationService, walletService, chatPresenceService);

        me = new User("+998901112233", "h", Role.WORKER);
        ReflectionTestUtils.setField(me, "id", 1L);
        peer = new User("+998909998877", "h", Role.EMPLOYER);
        ReflectionTestUtils.setField(peer, "id", 2L);

        thread = new ChatThread();
        ReflectionTestUtils.setField(thread, "id", 55L);
        thread.setUser1(me);
        thread.setUser2(peer);
        thread.setLastMessageAt(Instant.now());

        EmployerProfile ep = new EmployerProfile();
        ep.setUser(peer);
        ep.setFirstName("Dilshod");
        ep.setLastName("Karimov");

        when(threadRepository.findWithUsersById(55L)).thenReturn(Optional.of(thread));
        when(workerProfileRepository.findByUserIdIn(any())).thenReturn(List.of());
        when(employerProfileRepository.findByUserIdIn(any())).thenReturn(List.of(ep));
    }

    @Test
    void openingOrReadingThreadClearsChatNotificationsForThatThread() {
        when(messageRepository.markThreadMessagesRead(55L, 1L)).thenReturn(2);
        when(messageRepository.findByThreadOrderByCreatedDesc(eq(55L), any(Pageable.class))).thenReturn(List.of());

        chatService.getMessages(me, 55L, 0, 100);
        verify(notificationService).clearChatNotificationsForThread(1L, 55L, "Dilshod Karimov");

        chatService.markThreadRead(me, 55L);
        verify(notificationService, times(2)).clearChatNotificationsForThread(1L, 55L, "Dilshod Karimov");

        chatService.markAllRead(me);
        verify(notificationService).clearAllChatNotifications(1L);
    }

    @Test
    void listThreadsUsesBatchedQueries() {
        ChatMessage latest = new ChatMessage();
        ReflectionTestUtils.setField(latest, "id", 900L);
        latest.setThread(thread);
        latest.setSender(peer);
        latest.setMessageType(ChatMessageType.TEXT);
        latest.setTextContent("Salom");

        when(threadRepository.findAllForUser(1L)).thenReturn(List.of(thread));
        when(messageRepository.findLatestMessagesForThreads(List.of(55L))).thenReturn(List.of(latest));
        when(messageRepository.countUnreadByThreadIds(List.of(55L), 1L))
                .thenReturn(List.<Object[]>of(new Object[]{55L, 3L}));

        var list = chatService.listThreads(me);
        assertThat(list).hasSize(1);
        assertThat(list.get(0).lastMessagePreview()).isEqualTo("Salom");
        assertThat(list.get(0).unreadCount()).isEqualTo(3L);
        verify(messageRepository, never()).findTopByThreadIdOrderByCreatedAtDescIdDesc(any());
    }
}
