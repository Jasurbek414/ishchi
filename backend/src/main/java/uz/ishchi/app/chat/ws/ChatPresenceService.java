package uz.ishchi.app.chat.ws;

import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import uz.ishchi.app.chat.ChatThreadRepository;
import uz.ishchi.app.chat.dto.ChatMessageDto;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;

import java.time.Duration;
import java.time.Instant;
import java.util.*;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Tracks real-time WebSocket presence (`online` / `offline` / `lastSeenAt`),
 * ephemeral per-thread typing indicators (`yozmoqda...`), and pushes instant
 * chat events to connected users without hitting PostgreSQL on every keystroke.
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class ChatPresenceService {

    public static final Duration ONLINE_WINDOW = Duration.ofMinutes(2);
    public static final Duration TYPING_TTL = Duration.ofSeconds(5);

    private record TypingEntry(Long peerUserId, Instant expiresAt) {}

    private final UserRepository userRepository;
    private final ChatThreadRepository threadRepository;
    private final ObjectMapper objectMapper;

    private final ConcurrentHashMap<Long, Set<WebSocketSession>> sessionsByUser = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<Long, Instant> explicitOfflineAt = new ConcurrentHashMap<>();
    private final ConcurrentHashMap<Long, ConcurrentHashMap<Long, TypingEntry>> typingByThread = new ConcurrentHashMap<>();

    public void registerSession(Long userId, WebSocketSession session) {
        if (userId == null || session == null) return;
        Set<WebSocketSession> set = sessionsByUser.computeIfAbsent(userId, k -> ConcurrentHashMap.newKeySet());
        boolean becameOnline = set.isEmpty();
        set.add(session);
        explicitOfflineAt.remove(userId);

        Instant now = touchUserLastSeenInDb(userId, false);
        if (becameOnline) {
            broadcastPresenceToPeers(userId, true, now);
        }
    }

    public void unregisterSession(Long userId, WebSocketSession session) {
        if (userId == null) return;
        Set<WebSocketSession> set = sessionsByUser.get(userId);
        if (set != null && session != null) {
            set.remove(session);
            if (!set.isEmpty()) {
                return;
            }
            sessionsByUser.remove(userId, set);
        }
        if (hasActiveSession(userId)) return;

        Instant now = touchUserLastSeenInDb(userId, true);
        explicitOfflineAt.put(userId, now);
        clearAllTypingForUser(userId);
        broadcastPresenceToPeers(userId, false, now);
    }

    public void setExplicitPresence(Long userId, boolean online) {
        if (userId == null) return;
        if (online) {
            explicitOfflineAt.remove(userId);
            Instant now = touchUserLastSeenInDb(userId, true);
            broadcastPresenceToPeers(userId, true, now);
        } else if (!hasActiveSession(userId)) {
            Instant now = touchUserLastSeenInDb(userId, true);
            explicitOfflineAt.put(userId, now);
            clearAllTypingForUser(userId);
            broadcastPresenceToPeers(userId, false, now);
        }
    }

    public void heartbeat(Long userId) {
        if (userId == null) return;
        explicitOfflineAt.remove(userId);
        touchUserLastSeenInDb(userId, false);
    }

    public boolean hasActiveSession(Long userId) {
        if (userId == null) return false;
        Set<WebSocketSession> set = sessionsByUser.get(userId);
        if (set == null || set.isEmpty()) return false;
        set.removeIf(s -> !s.isOpen());
        return !set.isEmpty();
    }

    /**
     * Hybrid online detection:
     * 1) Active WebSocket session -> online immediately.
     * 2) Explicit WS/lifecycle offline newer than last DB ping -> offline immediately.
     * 3) Legacy HTTP clients -> online if lastSeenAt is within ONLINE_WINDOW (2 minutes).
     */
    public boolean isOnline(User peer) {
        if (peer == null || peer.getId() == null) return false;
        if (!peer.isShowOnlineStatus()) return false;
        if (hasActiveSession(peer.getId())) return true;
        Instant lastSeen = peer.getLastSeenAt();
        Instant offlineAt = explicitOfflineAt.get(peer.getId());
        if (offlineAt != null && (lastSeen == null || !lastSeen.isAfter(offlineAt))) {
            return false;
        }
        return lastSeen != null && Duration.between(lastSeen, Instant.now()).compareTo(ONLINE_WINDOW) <= 0;
    }

    public Instant effectiveLastSeen(User peer) {
        if (peer == null || peer.getId() == null) return null;
        if (!peer.isShowOnlineStatus()) return null;
        Instant lastSeen = peer.getLastSeenAt();
        Instant offlineAt = explicitOfflineAt.get(peer.getId());
        if (offlineAt != null && (lastSeen == null || offlineAt.isAfter(lastSeen))) {
            return offlineAt;
        }
        return lastSeen;
    }

    public void setTyping(Long threadId, Long typerUserId, Long peerUserId, boolean typing) {
        if (threadId == null || typerUserId == null || peerUserId == null) return;
        if (typing) {
            ConcurrentHashMap<Long, TypingEntry> map =
                    typingByThread.computeIfAbsent(threadId, k -> new ConcurrentHashMap<>());
            map.put(typerUserId, new TypingEntry(peerUserId, Instant.now().plus(TYPING_TTL)));
        } else {
            Map<Long, TypingEntry> map = typingByThread.get(threadId);
            if (map != null) {
                map.remove(typerUserId);
                if (map.isEmpty()) typingByThread.remove(threadId, map);
            }
        }

        sendToUser(peerUserId, Map.of(
                "type", "typing",
                "threadId", threadId,
                "userId", typerUserId,
                "typing", typing
        ));
    }

    public void clearTyping(Long threadId, Long typerUserId, Long peerUserId) {
        Map<Long, TypingEntry> map = typingByThread.get(threadId);
        if (map != null && map.remove(typerUserId) != null) {
            if (map.isEmpty()) typingByThread.remove(threadId, map);
            if (peerUserId != null) {
                sendToUser(peerUserId, Map.of(
                        "type", "typing",
                        "threadId", threadId,
                        "userId", typerUserId,
                        "typing", false
                ));
            }
        }
    }

    public boolean isPeerTyping(Long threadId, Long peerUserId) {
        if (threadId == null || peerUserId == null) return false;
        Map<Long, TypingEntry> map = typingByThread.get(threadId);
        if (map == null) return false;
        TypingEntry entry = map.get(peerUserId);
        if (entry == null) return false;
        if (entry.expiresAt().isBefore(Instant.now())) {
            map.remove(peerUserId, entry);
            return false;
        }
        return true;
    }

    @Scheduled(fixedDelay = 2500)
    public void sweepExpiredTyping() {
        Instant now = Instant.now();
        for (Map.Entry<Long, ConcurrentHashMap<Long, TypingEntry>> threadEntry : typingByThread.entrySet()) {
            Long threadId = threadEntry.getKey();
            ConcurrentHashMap<Long, TypingEntry> typers = threadEntry.getValue();
            Iterator<Map.Entry<Long, TypingEntry>> it = typers.entrySet().iterator();
            while (it.hasNext()) {
                Map.Entry<Long, TypingEntry> e = it.next();
                if (!e.getValue().expiresAt().isAfter(now)) {
                    Long typerId = e.getKey();
                    Long peerId = e.getValue().peerUserId();
                    it.remove();
                    sendToUser(peerId, Map.of(
                            "type", "typing",
                            "threadId", threadId,
                            "userId", typerId,
                            "typing", false
                    ));
                }
            }
            if (typers.isEmpty()) {
                typingByThread.remove(threadId, typers);
            }
        }
    }

    public void pushMessageAfterCommit(Long threadId, Long senderId, ChatMessageDto senderDto,
                                       Long peerId, ChatMessageDto peerDto) {
        runAfterCommit(() -> {
            clearTyping(threadId, senderId, peerId);
            sendToUser(peerId, Map.of(
                    "type", "message",
                    "threadId", threadId,
                    "message", peerDto
            ));
            // Notify sender's own devices/tabs with isMe=true so messages stay on the right side.
            sendToUser(senderId, Map.of(
                    "type", "message",
                    "threadId", threadId,
                    "message", senderDto
            ));
        });
    }

    public void pushMessageUpdatedAfterCommit(Long threadId, Long senderId, ChatMessageDto senderDto,
                                              Long peerId, ChatMessageDto peerDto) {
        runAfterCommit(() -> {
            sendToUser(senderId, Map.of(
                    "type", "message_updated",
                    "threadId", threadId,
                    "message", senderDto
            ));
            sendToUser(peerId, Map.of(
                    "type", "message_updated",
                    "threadId", threadId,
                    "message", peerDto
            ));
        });
    }

    public void pushReadReceiptAfterCommit(Long threadId, Long senderUserIdToNotify, Long readerUserId) {
        runAfterCommit(() -> sendToUser(senderUserIdToNotify, Map.of(
                "type", "read",
                "threadId", threadId,
                "readerId", readerUserId
        )));
    }

    private void clearAllTypingForUser(Long userId) {
        for (Map.Entry<Long, ConcurrentHashMap<Long, TypingEntry>> threadEntry : typingByThread.entrySet()) {
            TypingEntry removed = threadEntry.getValue().remove(userId);
            if (removed != null) {
                sendToUser(removed.peerUserId(), Map.of(
                        "type", "typing",
                        "threadId", threadEntry.getKey(),
                        "userId", userId,
                        "typing", false
                ));
            }
        }
    }

    private void broadcastPresenceToPeers(Long userId, boolean online, Instant lastSeenAt) {
        try {
            boolean showStatus = userRepository.findById(userId)
                    .map(User::isShowOnlineStatus)
                    .orElse(true);
            if (!showStatus) return;
            List<Long> peerIds = threadRepository.findPeerIdsForUser(userId);
            if (peerIds.isEmpty()) return;
            Map<String, Object> payload = Map.of(
                    "type", "presence",
                    "userId", userId,
                    "online", online,
                    "lastSeenAt", lastSeenAt.toString()
            );
            for (Long peerId : peerIds) {
                sendToUser(peerId, payload);
            }
        } catch (Exception e) {
            log.debug("Presence broadcast error for user {}: {}", userId, e.getMessage());
        }
    }

    private Instant touchUserLastSeenInDb(Long userId, boolean force) {
        Instant now = Instant.now();
        try {
            userRepository.findById(userId).ifPresent(user -> {
                if (force || user.getLastSeenAt() == null
                        || Duration.between(user.getLastSeenAt(), now).toSeconds() >= 20) {
                    user.setLastSeenAt(now);
                    userRepository.save(user);
                }
            });
        } catch (Exception e) {
            log.debug("touchLastSeen error for user {}: {}", userId, e.getMessage());
        }
        return now;
    }

    public void sendToUser(Long userId, Object payload) {
        if (userId == null) return;
        Set<WebSocketSession> sessions = sessionsByUser.get(userId);
        if (sessions == null || sessions.isEmpty()) return;

        final String json;
        try {
            json = objectMapper.writeValueAsString(payload);
        } catch (Exception e) {
            log.debug("WS serialize error: {}", e.getMessage());
            return;
        }

        TextMessage textMsg = new TextMessage(json);
        for (WebSocketSession session : sessions) {
            if (!session.isOpen()) {
                sessions.remove(session);
                continue;
            }
            try {
                synchronized (session) {
                    if (session.isOpen()) {
                        session.sendMessage(textMsg);
                    }
                }
            } catch (Exception e) {
                log.debug("WS send error for user {}: {}", userId, e.getMessage());
                sessions.remove(session);
            }
        }
    }

    private void runAfterCommit(Runnable action) {
        if (TransactionSynchronizationManager.isSynchronizationActive()
                && TransactionSynchronizationManager.isActualTransactionActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    action.run();
                }
            });
        } else {
            action.run();
        }
    }
}
