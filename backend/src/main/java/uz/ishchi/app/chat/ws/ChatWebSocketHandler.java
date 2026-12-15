package uz.ishchi.app.chat.ws;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.lang.NonNull;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;
import uz.ishchi.app.chat.ChatThread;
import uz.ishchi.app.chat.ChatThreadRepository;
import uz.ishchi.app.user.User;

import java.util.Map;

@Slf4j
@Component
@RequiredArgsConstructor
public class ChatWebSocketHandler extends TextWebSocketHandler {

    static final String ATTR_USER_ID = "userId";

    private final ChatPresenceService presenceService;
    private final ChatThreadRepository threadRepository;
    private final ObjectMapper objectMapper;

    @Override
    public void afterConnectionEstablished(@NonNull WebSocketSession session) throws Exception {
        Long userId = extractUserId(session);
        if (userId == null) {
            session.close(CloseStatus.POLICY_VIOLATION);
            return;
        }
        presenceService.registerSession(userId, session);
    }

    @Override
    protected void handleTextMessage(@NonNull WebSocketSession session, @NonNull TextMessage message) {
        Long userId = extractUserId(session);
        if (userId == null) return;

        try {
            JsonNode root = objectMapper.readTree(message.getPayload());
            String type = root.path("type").asText("");
            switch (type) {
                case "ping" -> {
                    presenceService.touchSession(userId, session);
                    synchronized (session) {
                        if (session.isOpen()) {
                            session.sendMessage(new TextMessage("{\"type\":\"pong\"}"));
                        }
                    }
                }
                case "typing" -> {
                    presenceService.touchSession(userId, session);
                    long threadId = root.path("threadId").asLong(-1);
                    boolean typing = root.path("typing").asBoolean(true);
                    if (threadId <= 0) return;
                    ChatThread thread = threadRepository.findWithUsersById(threadId).orElse(null);
                    if (thread == null || !thread.involves(userId)) return;
                    User peer = thread.peerOf(userId);
                    presenceService.setTyping(threadId, userId, peer.getId(), typing);
                }
                case "presence" -> {
                    boolean online = root.path("online").asBoolean(true);
                    if (online) {
                        presenceService.touchSession(userId, session);
                    } else {
                        presenceService.unregisterSession(userId, session);
                        session.close(CloseStatus.NORMAL);
                    }
                }
                default -> {
                    // Ignore unknown client event types safely for forward compatibility
                }
            }
        } catch (Exception e) {
            log.debug("Ignoring invalid WS frame from user {}: {}", userId, e.getMessage());
        }
    }

    @Override
    public void afterConnectionClosed(@NonNull WebSocketSession session, @NonNull CloseStatus status) {
        Long userId = extractUserId(session);
        if (userId != null) {
            presenceService.unregisterSession(userId, session);
        }
    }

    @Override
    public void handleTransportError(@NonNull WebSocketSession session, @NonNull Throwable exception) throws Exception {
        Long userId = extractUserId(session);
        if (userId != null) {
            presenceService.unregisterSession(userId, session);
        }
        if (session.isOpen()) {
            session.close(CloseStatus.SERVER_ERROR);
        }
    }

    private Long extractUserId(WebSocketSession session) {
        Map<String, Object> attrs = session.getAttributes();
        Object raw = attrs.get(ATTR_USER_ID);
        return raw instanceof Long id ? id : null;
    }
}
