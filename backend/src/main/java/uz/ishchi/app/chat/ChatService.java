package uz.ishchi.app.chat;

import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import uz.ishchi.app.chat.dto.*;
import uz.ishchi.app.common.FileStorageService;
import uz.ishchi.app.common.JobStatus;
import uz.ishchi.app.common.Role;
import uz.ishchi.app.common.exception.ApiException;
import uz.ishchi.app.job.Job;
import uz.ishchi.app.job.JobRepository;
import uz.ishchi.app.notification.NotificationService;
import uz.ishchi.app.profile.EmployerProfile;
import uz.ishchi.app.profile.EmployerProfileRepository;
import uz.ishchi.app.profile.WorkerProfile;
import uz.ishchi.app.profile.WorkerProfileRepository;
import uz.ishchi.app.user.User;
import uz.ishchi.app.user.UserRepository;
import uz.ishchi.app.wallet.WalletService;

import java.time.Duration;
import java.time.Instant;
import java.util.*;

@Service
@RequiredArgsConstructor
public class ChatService {

    private static final Duration ONLINE_WINDOW = Duration.ofMinutes(2);

    private final ChatThreadRepository threadRepository;
    private final ChatMessageRepository messageRepository;
    private final UserRepository userRepository;
    private final WorkerProfileRepository workerProfileRepository;
    private final EmployerProfileRepository employerProfileRepository;
    private final JobRepository jobRepository;
    private final FileStorageService fileStorageService;
    private final NotificationService notificationService;
    private final WalletService walletService;

    private record PeerMeta(String name, String phone, String avatarUrl, String roleLabel, String subtitle) {}

    private void touchLastSeen(User user) {
        if (user == null || user.getId() == null) return;
        Instant now = Instant.now();
        if (user.getLastSeenAt() == null || Duration.between(user.getLastSeenAt(), now).toSeconds() >= 20) {
            user.setLastSeenAt(now);
            userRepository.save(user);
        }
    }

    private boolean isOnline(User peer) {
        return peer != null && peer.getLastSeenAt() != null
                && Duration.between(peer.getLastSeenAt(), Instant.now()).compareTo(ONLINE_WINDOW) <= 0;
    }

    private Map<Long, PeerMeta> resolvePeerMetas(Collection<User> users) {
        if (users.isEmpty()) return Map.of();
        List<Long> ids = users.stream().map(User::getId).distinct().toList();
        Map<Long, WorkerProfile> workers = new HashMap<>();
        for (WorkerProfile wp : workerProfileRepository.findByUserIdIn(ids)) {
            workers.put(wp.getUser().getId(), wp);
        }
        Map<Long, EmployerProfile> employers = new HashMap<>();
        for (EmployerProfile ep : employerProfileRepository.findByUserIdIn(ids)) {
            employers.put(ep.getUser().getId(), ep);
        }

        Map<Long, PeerMeta> result = new HashMap<>();
        for (User u : users) {
            WorkerProfile wp = workers.get(u.getId());
            EmployerProfile ep = employers.get(u.getId());
            String name = null;
            String avatar = null;
            String subtitle = null;

            if (u.getRole() == Role.WORKER && wp != null) {
                name = (wp.getFirstName() + " " + wp.getLastName()).trim();
                avatar = wp.getAvatarUrl();
                subtitle = wp.getRegion() != null ? wp.getRegion().getName() : "Mutaxassis";
            } else if (u.getRole() == Role.EMPLOYER && ep != null) {
                name = (ep.getFirstName() + " " + ep.getLastName()).trim();
                avatar = ep.getAvatarUrl();
                subtitle = ep.getRegion() != null ? ep.getRegion().getName() : "Ish beruvchi";
            }

            if (name == null || name.isBlank()) {
                if (wp != null) {
                    name = (wp.getFirstName() + " " + wp.getLastName()).trim();
                    avatar = wp.getAvatarUrl();
                    subtitle = wp.getRegion() != null ? wp.getRegion().getName() : "Mutaxassis";
                } else if (ep != null) {
                    name = (ep.getFirstName() + " " + ep.getLastName()).trim();
                    avatar = ep.getAvatarUrl();
                    subtitle = ep.getRegion() != null ? ep.getRegion().getName() : "Ish beruvchi";
                } else {
                    name = u.getPhone();
                    subtitle = "Foydalanuvchi";
                }
            }

            if (avatar == null && ep != null) avatar = ep.getAvatarUrl();
            if (avatar == null && wp != null) avatar = wp.getAvatarUrl();

            result.put(u.getId(), new PeerMeta(name, u.getPhone(), avatar, u.getRole().name(), subtitle));
        }
        return result;
    }

    private String statusLabel(Job job) {
        if (job == null || job.getStatus() == null) return null;
        return switch (job.getStatus()) {
            case ACTIVE -> "Faol";
            case IN_PROGRESS -> "Jarayonda";
            case COMPLETED -> "Yakunlangan";
            case CANCELLED -> "Bekor qilingan";
            case EXPIRED -> "Muddati tugagan";
        };
    }

    private ChatThreadDto toThreadDto(ChatThread t, Long currentUserId, PeerMeta meta, ChatMessage lastMsg, long unreadCount) {
        User peer = t.peerOf(currentUserId);
        Job job = t.getJob();
        String preview = "";
        ChatMessageType lastType = ChatMessageType.TEXT;
        boolean lastFromMe = false;
        boolean lastRead = false;
        if (lastMsg != null) {
            lastFromMe = lastMsg.getSender().getId().equals(currentUserId);
            lastRead = lastMsg.isRead();
            lastType = lastMsg.getMessageType();
            if (lastMsg.isDeleted()) {
                preview = "Xabar o'chirildi";
            } else if (lastType == ChatMessageType.IMAGE) {
                preview = (lastMsg.getTextContent() != null && !lastMsg.getTextContent().isBlank())
                        ? lastMsg.getTextContent()
                        : "Rasm jo'natildi";
            } else if (lastType == ChatMessageType.LOCATION) {
                preview = lastMsg.getLocationAddress() != null ? lastMsg.getLocationAddress() : "Joylashuv";
            } else {
                preview = lastMsg.getTextContent() != null ? lastMsg.getTextContent() : "";
            }
        }
        String orderTitle = t.getOrderTitle();
        if ((orderTitle == null || orderTitle.isBlank()) && job != null) {
            orderTitle = job.getTitle();
        }
        return new ChatThreadDto(
                t.getId(),
                peer.getId(),
                meta.name(),
                meta.phone(),
                meta.avatarUrl(),
                meta.roleLabel(),
                isOnline(peer),
                peer.getLastSeenAt(),
                job != null ? job.getId() : null,
                job != null ? "Buyurtma #" + job.getId() : null,
                orderTitle,
                statusLabel(job),
                t.getCategory(),
                t.isArchivedFor(currentUserId),
                unreadCount,
                preview,
                lastType,
                lastFromMe,
                lastRead,
                t.getLastMessageAt()
        );
    }

    private ChatMessageDto toMessageDto(ChatMessage m, Long currentUserId, Map<Long, String> nameCache) {
        ChatMessage reply = m.getReplyTo();
        String replySenderName = null;
        String replyPreview = null;
        if (reply != null) {
            Long rsId = reply.getSender().getId();
            replySenderName = nameCache.getOrDefault(rsId, reply.getSender().getPhone());
            if (reply.isDeleted()) {
                replyPreview = "Xabar o'chirildi";
            } else if (reply.getMessageType() == ChatMessageType.IMAGE) {
                replyPreview = reply.getTextContent() != null && !reply.getTextContent().isBlank()
                        ? reply.getTextContent() : "Rasm";
            } else if (reply.getMessageType() == ChatMessageType.LOCATION) {
                replyPreview = reply.getLocationAddress() != null ? reply.getLocationAddress() : "Joylashuv";
            } else {
                replyPreview = reply.getTextContent();
            }
        }
        return new ChatMessageDto(
                m.getId(),
                m.getThread().getId(),
                m.getSender().getId(),
                m.getSender().getId().equals(currentUserId),
                m.getMessageType(),
                m.isDeleted() ? "Xabar o'chirildi" : m.getTextContent(),
                m.isDeleted() ? null : m.getMediaUrl(),
                m.isDeleted() ? null : m.getLocationAddress(),
                m.isDeleted() ? null : m.getLatitude(),
                m.isDeleted() ? null : m.getLongitude(),
                m.isRead(),
                m.getEditedAt() != null,
                m.isDeleted(),
                reply != null ? reply.getId() : null,
                replySenderName,
                replyPreview,
                m.getCreatedAt()
        );
    }

    @Transactional
    public List<ChatThreadDto> listThreads(User currentUser) {
        touchLastSeen(currentUser);
        List<ChatThread> threads = threadRepository.findAllForUser(currentUser.getId());
        if (threads.isEmpty()) return List.of();

        List<User> peers = threads.stream().map(t -> t.peerOf(currentUser.getId())).toList();
        Map<Long, PeerMeta> metas = resolvePeerMetas(peers);

        List<ChatThreadDto> result = new ArrayList<>(threads.size());
        for (ChatThread t : threads) {
            User peer = t.peerOf(currentUser.getId());
            PeerMeta meta = metas.getOrDefault(peer.getId(),
                    new PeerMeta(peer.getPhone(), peer.getPhone(), null, peer.getRole().name(), ""));
            ChatMessage lastMsg = messageRepository.findTopByThreadIdOrderByCreatedAtDescIdDesc(t.getId()).orElse(null);
            long unread = messageRepository.countByThreadIdAndSenderIdNotAndReadFalseAndDeletedFalse(
                    t.getId(), currentUser.getId());
            result.add(toThreadDto(t, currentUser.getId(), meta, lastMsg, unread));
        }
        return result;
    }

    @Transactional
    public long getUnreadTotal(User currentUser) {
        touchLastSeen(currentUser);
        return messageRepository.countTotalUnreadForUser(currentUser.getId());
    }

    @Transactional
    public List<ChatContactDto> searchContacts(User currentUser, String query) {
        touchLastSeen(currentUser);
        String q = query == null ? "" : query.trim().toLowerCase(Locale.ROOT);
        List<User> candidates = userRepository.findAll().stream()
                .filter(u -> u.isActive() && !u.getId().equals(currentUser.getId()) && u.getRole() != Role.ADMIN)
                .toList();
        Map<Long, PeerMeta> metas = resolvePeerMetas(candidates);
        List<ChatContactDto> out = new ArrayList<>();
        for (User u : candidates) {
            PeerMeta meta = metas.get(u.getId());
            if (meta == null) continue;
            if (!q.isEmpty()) {
                boolean matchName = meta.name().toLowerCase(Locale.ROOT).contains(q);
                boolean matchPhone = meta.phone().toLowerCase(Locale.ROOT).contains(q);
                boolean matchSub = meta.subtitle() != null && meta.subtitle().toLowerCase(Locale.ROOT).contains(q);
                if (!matchName && !matchPhone && !matchSub) continue;
            }
            out.add(new ChatContactDto(
                    u.getId(),
                    meta.name(),
                    meta.phone(),
                    meta.avatarUrl(),
                    meta.roleLabel(),
                    meta.subtitle(),
                    isOnline(u),
                    u.getLastSeenAt()
            ));
            if (out.size() >= 40) break;
        }
        return out;
    }

    @Transactional
    public ChatThreadDto openThread(User currentUser, OpenThreadRequest req) {
        touchLastSeen(currentUser);
        Long targetUserId = req.peerUserId();
        Job linkedJob = null;

        if (req.jobId() != null) {
            linkedJob = jobRepository.findById(req.jobId())
                    .orElseThrow(() -> ApiException.notFound("Buyurtma topilmadi"));
            if (targetUserId == null) {
                targetUserId = linkedJob.getEmployer().getUser().getId();
            }
        } else if (req.workerId() != null && targetUserId == null) {
            WorkerProfile wp = workerProfileRepository.findById(req.workerId())
                    .orElseThrow(() -> ApiException.notFound("Mutaxassis topilmadi"));
            targetUserId = wp.getUser().getId();
        } else if (req.employerId() != null && targetUserId == null) {
            EmployerProfile ep = employerProfileRepository.findById(req.employerId())
                    .orElseThrow(() -> ApiException.notFound("Ish beruvchi topilmadi"));
            targetUserId = ep.getUser().getId();
        }

        if (targetUserId == null) {
            throw ApiException.badRequest("Suhbatdosh aniqlanmadi");
        }
        if (targetUserId.equals(currentUser.getId())) {
            throw ApiException.badRequest("O'zingiz bilan chat ochib bo'lmaydi");
        }

        User peer = userRepository.findById(targetUserId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        if (!peer.isActive()) {
            throw ApiException.badRequest("Foydalanuvchi faol emas");
        }

        long minId = Math.min(currentUser.getId(), peer.getId());
        long maxId = Math.max(currentUser.getId(), peer.getId());
        final User u1 = currentUser.getId() < peer.getId() ? currentUser : peer;
        final User u2 = currentUser.getId() < peer.getId() ? peer : currentUser;

        ChatThread thread = threadRepository.findByPair(minId, maxId).orElseGet(() -> {
            ChatThread created = new ChatThread();
            created.setUser1(u1);
            created.setUser2(u2);
            created.setLastMessageAt(Instant.now());
            return created;
        });

        if (linkedJob != null) {
            thread.setJob(linkedJob);
            thread.setOrderTitle(linkedJob.getTitle());
            thread.setCategory("ORDERS");
        } else {
            if (req.orderTitle() != null && !req.orderTitle().isBlank()) {
                thread.setOrderTitle(req.orderTitle().trim());
            }
            if ("ORDERS".equalsIgnoreCase(req.category())) {
                thread.setCategory("ORDERS");
            } else if (thread.getId() == null) {
                thread.setCategory("SERVICES");
            }
        }
        thread.setArchivedFor(currentUser.getId(), false);
        thread = threadRepository.save(thread);

        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(peer));
        PeerMeta meta = metas.getOrDefault(peer.getId(),
                new PeerMeta(peer.getPhone(), peer.getPhone(), null, peer.getRole().name(), ""));
        ChatMessage lastMsg = messageRepository.findTopByThreadIdOrderByCreatedAtDescIdDesc(thread.getId()).orElse(null);
        long unread = messageRepository.countByThreadIdAndSenderIdNotAndReadFalseAndDeletedFalse(
                thread.getId(), currentUser.getId());
        return toThreadDto(thread, currentUser.getId(), meta, lastMsg, unread);
    }

    private ChatThread requireParticipant(Long threadId, Long userId) {
        ChatThread thread = threadRepository.findWithUsersById(threadId)
                .orElseThrow(() -> ApiException.notFound("Suhbat topilmadi"));
        if (!thread.involves(userId)) {
            throw ApiException.forbidden("Bu suhbatga kirish huquqingiz yo'q");
        }
        return thread;
    }

    @Transactional
    public ChatThreadDto getThreadDetails(User currentUser, Long threadId) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        User peer = thread.peerOf(currentUser.getId());
        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(peer));
        PeerMeta meta = metas.getOrDefault(peer.getId(),
                new PeerMeta(peer.getPhone(), peer.getPhone(), null, peer.getRole().name(), ""));
        ChatMessage lastMsg = messageRepository.findTopByThreadIdOrderByCreatedAtDescIdDesc(thread.getId()).orElse(null);
        long unread = messageRepository.countByThreadIdAndSenderIdNotAndReadFalseAndDeletedFalse(
                thread.getId(), currentUser.getId());
        return toThreadDto(thread, currentUser.getId(), meta, lastMsg, unread);
    }

    @Transactional
    public List<ChatMessageDto> getMessages(User currentUser, Long threadId, int page, int size) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        messageRepository.markThreadMessagesRead(thread.getId(), currentUser.getId());

        List<ChatMessage> list = messageRepository.findByThreadOrderByCreatedAsc(
                thread.getId(), PageRequest.of(page, Math.min(size, 200)));
        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        Map<Long, String> names = new HashMap<>();
        metas.forEach((k, v) -> names.put(k, v.name()));
        return list.stream().map(m -> toMessageDto(m, currentUser.getId(), names)).toList();
    }

    @Transactional
    public ChatMessageDto sendMessage(User currentUser, Long threadId, SendMessageRequest req) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        ChatMessageType type = req.type() != null ? req.type() : ChatMessageType.TEXT;

        if (type == ChatMessageType.TEXT) {
            if (req.text() == null || req.text().trim().isEmpty()) {
                throw ApiException.badRequest("Xabar matni bo'sh bo'lmasligi kerak");
            }
        } else if (type == ChatMessageType.LOCATION) {
            if (req.latitude() == null || req.longitude() == null) {
                throw ApiException.badRequest("Manzil koordinatalari ko'rsatilmagan");
            }
        } else {
            throw ApiException.badRequest("Rasm yuborish uchun /media endpointidan foydalaning");
        }

        ChatMessage replyTo = null;
        if (req.replyToId() != null) {
            replyTo = messageRepository.findById(req.replyToId())
                    .filter(r -> r.getThread().getId().equals(thread.getId()))
                    .orElse(null);
        }

        ChatMessage m = new ChatMessage();
        m.setThread(thread);
        m.setSender(currentUser);
        m.setReplyTo(replyTo);
        m.setMessageType(type);
        m.setTextContent(req.text() != null ? req.text().trim() : null);
        m.setLocationAddress(req.locationAddress() != null ? req.locationAddress().trim() : null);
        m.setLatitude(req.latitude());
        m.setLongitude(req.longitude());
        m.setRead(false);
        m = messageRepository.save(m);

        Instant now = Instant.now();
        thread.setLastMessageAt(now);
        thread.setUser1Archived(false);
        thread.setUser2Archived(false);
        threadRepository.save(thread);

        notifyPeer(currentUser, thread, m);
        walletService.recordDailyActivityBonus(currentUser);
        walletService.awardChatBonus(currentUser);

        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        Map<Long, String> names = new HashMap<>();
        metas.forEach((k, v) -> names.put(k, v.name()));
        return toMessageDto(m, currentUser.getId(), names);
    }

    @Transactional
    public ChatMessageDto sendImageMessage(User currentUser, Long threadId, MultipartFile file, String caption, Long replyToId) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        String mediaUrl = fileStorageService.storeChatImage(file);

        ChatMessage replyTo = null;
        if (replyToId != null) {
            replyTo = messageRepository.findById(replyToId)
                    .filter(r -> r.getThread().getId().equals(thread.getId()))
                    .orElse(null);
        }

        ChatMessage m = new ChatMessage();
        m.setThread(thread);
        m.setSender(currentUser);
        m.setReplyTo(replyTo);
        m.setMessageType(ChatMessageType.IMAGE);
        m.setMediaUrl(mediaUrl);
        m.setTextContent(caption != null && !caption.isBlank() ? caption.trim() : null);
        m.setRead(false);
        m = messageRepository.save(m);

        thread.setLastMessageAt(Instant.now());
        thread.setUser1Archived(false);
        thread.setUser2Archived(false);
        threadRepository.save(thread);

        notifyPeer(currentUser, thread, m);
        walletService.recordDailyActivityBonus(currentUser);
        walletService.awardChatBonus(currentUser);

        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        Map<Long, String> names = new HashMap<>();
        metas.forEach((k, v) -> names.put(k, v.name()));
        return toMessageDto(m, currentUser.getId(), names);
    }

    private void notifyPeer(User sender, ChatThread thread, ChatMessage msg) {
        try {
            User peer = thread.peerOf(sender.getId());
            Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(sender));
            String senderName = metas.getOrDefault(sender.getId(),
                    new PeerMeta(sender.getPhone(), sender.getPhone(), null, sender.getRole().name(), "")).name();
            String preview = switch (msg.getMessageType()) {
                case IMAGE -> (msg.getTextContent() != null && !msg.getTextContent().isBlank())
                        ? msg.getTextContent() : "📷 Rasm yubordi";
                case LOCATION -> "📍 " + (msg.getLocationAddress() != null ? msg.getLocationAddress() : "Joylashuv yubordi");
                case TEXT -> msg.getTextContent() != null ? msg.getTextContent() : "Yangi xabar";
            };
            notificationService.sendToUser(
                    peer,
                    senderName,
                    preview,
                    "CHAT",
                    Map.of("type", "chat", "threadId", String.valueOf(thread.getId()))
            );
        } catch (Exception ignored) {
        }
    }

    @Transactional
    public ChatMessageDto editMessage(User currentUser, Long messageId, String newText) {
        touchLastSeen(currentUser);
        ChatMessage m = messageRepository.findById(messageId)
                .orElseThrow(() -> ApiException.notFound("Xabar topilmadi"));
        if (!m.getSender().getId().equals(currentUser.getId())) {
            throw ApiException.forbidden("Faqat o'z xabaringizni tahrirlashingiz mumkin");
        }
        if (m.isDeleted()) {
            throw ApiException.badRequest("O'chirilgan xabarni tahrirlab bo'lmaydi");
        }
        m.setTextContent(newText.trim());
        m.setEditedAt(Instant.now());
        m = messageRepository.save(m);

        ChatThread thread = m.getThread();
        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        Map<Long, String> names = new HashMap<>();
        metas.forEach((k, v) -> names.put(k, v.name()));
        return toMessageDto(m, currentUser.getId(), names);
    }

    @Transactional
    public ChatMessageDto deleteMessage(User currentUser, Long messageId) {
        touchLastSeen(currentUser);
        ChatMessage m = messageRepository.findById(messageId)
                .orElseThrow(() -> ApiException.notFound("Xabar topilmadi"));
        if (!m.getSender().getId().equals(currentUser.getId())) {
            throw ApiException.forbidden("Faqat o'z xabaringizni o'chirishingiz mumkin");
        }
        m.setDeleted(true);
        m.setTextContent(null);
        m.setMediaUrl(null);
        m = messageRepository.save(m);

        ChatThread thread = m.getThread();
        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        Map<Long, String> names = new HashMap<>();
        metas.forEach((k, v) -> names.put(k, v.name()));
        return toMessageDto(m, currentUser.getId(), names);
    }

    @Transactional
    public void markThreadRead(User currentUser, Long threadId) {
        touchLastSeen(currentUser);
        requireParticipant(threadId, currentUser.getId());
        messageRepository.markThreadMessagesRead(threadId, currentUser.getId());
    }

    @Transactional
    public void markAllRead(User currentUser) {
        touchLastSeen(currentUser);
        messageRepository.markAllMessagesReadForUser(currentUser.getId());
    }

    @Transactional
    public void toggleArchive(User currentUser, Long threadId) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        thread.setArchivedFor(currentUser.getId(), !thread.isArchivedFor(currentUser.getId()));
        threadRepository.save(thread);
    }
}
