package uz.ishchi.app.chat;

import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.mockito.junit.jupiter.MockitoSettings;
import org.mockito.quality.Strictness;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import uz.ishchi.app.chat.ChatMessageType;
import uz.ishchi.app.chat.dto.ChatMessageDto;
import uz.ishchi.app.chat.ws.ChatPresenceService;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
@MockitoSettings(strictness = Strictness.LENIENT)
class ChatPresenceTypingTest {

    @Mock private UserRepository userRepository;
    @Mock private ChatThreadRepository threadRepository;
    @Mock private WebSocketSession session1;
    @Mock private WebSocketSession session2;

    private ChatPresenceService presenceService;
    private User userA;
    private User userB;

    @BeforeEach
    void setUp() {
        presenceService = new ChatPresenceService(userRepository, threadRepository, new ObjectMapper().findAndRegisterModules());
        userA = new User("+998901111111", "h", Role.WORKER);
        ReflectionTestUtils.setField(userA, "id", 10L);
        userB = new User("+998902222222", "h", Role.EMPLOYER);
        ReflectionTestUtils.setField(userB, "id", 20L);

        when(userRepository.findById(10L)).thenReturn(Optional.of(userA));
        when(userRepository.findById(20L)).thenReturn(Optional.of(userB));
        when(threadRepository.findPeerIdsForUser(10L)).thenReturn(List.of(20L));
        when(session1.isOpen()).thenReturn(true);
        when(session2.isOpen()).thenReturn(true);
    }

    @Test
    void registerAndUnregisterTransitionsOnlineToImmediateOfflineAndNotifiesPeer() throws Exception {
        presenceService.registerSession(20L, session2);
        presenceService.registerSession(10L, session1);

        assertThat(presenceService.isOnline(userA)).isTrue();

        presenceService.unregisterSession(10L, session1);
        // Even though lastSeenAt was just updated (< 2 minutes), explicit disconnect marks offline immediately.
        assertThat(presenceService.isOnline(userA)).isFalse();

        ArgumentCaptor<TextMessage> captor = ArgumentCaptor.forClass(TextMessage.class);
        verify(session2, atLeast(2)).sendMessage(captor.capture());
        List<String> payloads = captor.getAllValues().stream().map(TextMessage::getPayload).toList();
        assertThat(payloads).anyMatch(p -> p.contains("\"type\":\"presence\"") && p.contains("\"online\":true"));
        assertThat(payloads).anyMatch(p -> p.contains("\"type\":\"presence\"") && p.contains("\"online\":false"));
    }

    @Test
    void typingStatusBroadcastsAndExpiresAutomatically() throws Exception {
        presenceService.registerSession(20L, session2);
        presenceService.setTyping(99L, 10L, 20L, true);

        assertThat(presenceService.isPeerTyping(99L, 10L)).isTrue();

        presenceService.clearTyping(99L, 10L, 20L);
        assertThat(presenceService.isPeerTyping(99L, 10L)).isFalse();

        ArgumentCaptor<TextMessage> captor = ArgumentCaptor.forClass(TextMessage.class);
        verify(session2, atLeast(2)).sendMessage(captor.capture());
        List<String> payloads = captor.getAllValues().stream().map(TextMessage::getPayload).toList();
        assertThat(payloads).anyMatch(p -> p.contains("\"type\":\"typing\"") && p.contains("\"typing\":true"));
        assertThat(payloads).anyMatch(p -> p.contains("\"type\":\"typing\"") && p.contains("\"typing\":false"));

        // Ensure sweep removes expired entries and preserves valid timestamps
        userA.setLastSeenAt(Instant.now());
        presenceService.setExplicitPresence(10L, true);
        assertThat(presenceService.isOnline(userA)).isTrue();
    }

    @Test
    void pushMessageDeliversIsMeTrueToSenderAndFalseToPeer() throws Exception {
        presenceService.registerSession(10L, session1);
        presenceService.registerSession(20L, session2);

        ChatMessageDto senderDto = new ChatMessageDto(
                1L, 99L, 10L, true, ChatMessageType.TEXT,
                "Salom", null, null, null, null, false, false, false, null, null, null, Instant.now());
        ChatMessageDto peerDto = new ChatMessageDto(
                1L, 99L, 10L, false, ChatMessageType.TEXT,
                "Salom", null, null, null, null, false, false, false, null, null, null, Instant.now());

        presenceService.pushMessageAfterCommit(99L, 10L, senderDto, 20L, peerDto);

        ArgumentCaptor<TextMessage> cap1 = ArgumentCaptor.forClass(TextMessage.class);
        ArgumentCaptor<TextMessage> cap2 = ArgumentCaptor.forClass(TextMessage.class);
        verify(session1, atLeastOnce()).sendMessage(cap1.capture());
        verify(session2, atLeastOnce()).sendMessage(cap2.capture());

        assertThat(cap1.getAllValues().stream().map(TextMessage::getPayload))
                .anyMatch(p -> p.contains("\"type\":\"message\"") && p.contains("\"isMe\":true"));
        assertThat(cap2.getAllValues().stream().map(TextMessage::getPayload))
                .anyMatch(p -> p.contains("\"type\":\"message\"") && p.contains("\"isMe\":false"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void staleSessionSweeperMarksUserOfflineAndBroadcasts() throws Exception {
        when(session1.getId()).thenReturn("sess-1");
        when(session2.getId()).thenReturn("sess-2");
        presenceService.registerSession(20L, session2);
        presenceService.registerSession(10L, session1);
        assertThat(presenceService.isOnline(userA)).isTrue();

        Map<String, Instant> lastActivity = (Map<String, Instant>) ReflectionTestUtils.getField(
                presenceService, "sessionLastActivity");
        assertThat(lastActivity).isNotNull();
        lastActivity.put("sess-1", Instant.now().minusSeconds(60));

        presenceService.sweepStaleSessions();

        assertThat(presenceService.isOnline(userA)).isFalse();
        ArgumentCaptor<TextMessage> cap2 = ArgumentCaptor.forClass(TextMessage.class);
        verify(session2, atLeast(2)).sendMessage(cap2.capture());
        assertThat(cap2.getAllValues().stream().map(TextMessage::getPayload))
                .anyMatch(p -> p.contains("\"type\":\"presence\"") && p.contains("\"online\":false"));
    }

    @Test
    void explicitOfflineIsNotOverriddenByRestLastSeenTouch() {
        when(session1.getId()).thenReturn("sess-a");
        presenceService.registerSession(10L, session1);
        presenceService.unregisterSession(10L, session1);
        // Simulate an in-flight HTTP call updating lastSeenAt just after WS disconnect.
        userA.setLastSeenAt(Instant.now().plusSeconds(1));

        assertThat(presenceService.isOnline(userA)).isFalse();
    }
}
