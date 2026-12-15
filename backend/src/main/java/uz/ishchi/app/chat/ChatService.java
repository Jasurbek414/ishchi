package uz.ishchi.app.chat;

import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.multipart.MultipartFile;
import uz.ishchi.app.chat.dto.*;
import uz.ishchi.app.chat.ws.ChatPresenceService;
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
    private final ChatPresenceService chatPresenceService;

    private record PeerMeta(
            String name,
            String username,
            String phone,
            String avatarUrl,
            String roleLabel,
            String subtitle,
            Long workerProfileId
    ) {}

    private void touchLastSeen(User user) {
        if (user == null || user.getId() == null) return;
        Instant now = Instant.now();
        if (user.getLastSeenAt() == null || Duration.between(user.getLastSeenAt(), now).toSeconds() >= 20) {
            user.setLastSeenAt(now);
            userRepository.save(user);
        }
    }

    private boolean isOnline(User peer) {
        if (chatPresenceService != null) {
            return chatPresenceService.isOnline(peer);
        }
        return peer != null && peer.getLastSeenAt() != null
                && Duration.between(peer.getLastSeenAt(), Instant.now()).compareTo(ONLINE_WINDOW) <= 0;
    }

    private Instant effectiveLastSeen(User peer) {
        if (chatPresenceService != null) {
            return chatPresenceService.effectiveLastSeen(peer);
        }
        return peer != null ? peer.getLastSeenAt() : null;
    }

    private boolean isPeerTyping(Long threadId, Long peerUserId) {
        return chatPresenceService != null && chatPresenceService.isPeerTyping(threadId, peerUserId);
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

            result.put(u.getId(), new PeerMeta(
                    name,
                    u.getUsername(),
                    u.getPhone(),
                    avatar,
                    u.getRole().name(),
                    subtitle,
                    wp != null ? wp.getId() : null
            ));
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
                meta.username(),
                meta.phone(),
                meta.avatarUrl(),
                meta.roleLabel(),
                isOnline(peer),
                effectiveLastSeen(peer),
                isPeerTyping(t.getId(), peer.getId()),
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

        List<Long> threadIds = threads.stream().map(ChatThread::getId).toList();
        Map<Long, ChatMessage> latestByThread = new HashMap<>();
        for (ChatMessage msg : messageRepository.findLatestMessagesForThreads(threadIds)) {
            latestByThread.put(msg.getThread().getId(), msg);
        }
        Map<Long, Long> unreadByThread = new HashMap<>();
        for (Object[] row : messageRepository.countUnreadByThreadIds(threadIds, currentUser.getId())) {
            unreadByThread.put((Long) row[0], ((Number) row[1]).longValue());
        }

        List<ChatThreadDto> result = new ArrayList<>(threads.size());
        for (ChatThread t : threads) {
            User peer = t.peerOf(currentUser.getId());
            PeerMeta meta = metas.getOrDefault(peer.getId(),
                    new PeerMeta(peer.getPhone(), peer.getUsername(), peer.getPhone(), null, peer.getRole().name(), "", null));
            ChatMessage lastMsg = latestByThread.get(t.getId());
            long unread = unreadByThread.getOrDefault(t.getId(), 0L);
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
        String rawQ = query == null ? "" : query.trim();
        String q = rawQ.toLowerCase(Locale.ROOT);
        String qNoAt = q.startsWith("@") ? q.substring(1).trim() : q;
        String qDigits = digitsOnly(rawQ);

        List<User> candidates = userRepository.findAll().stream()
                .filter(u -> u.isActive() && u.isVerified() && !u.getId().equals(currentUser.getId()) && u.getRole() != Role.ADMIN)
                .toList();
        Map<Long, PeerMeta> metas = resolvePeerMetas(candidates);

        record ScoredContact(int score, ChatContactDto dto) {}
        List<ScoredContact> matched = new ArrayList<>();
        for (User u : candidates) {
            PeerMeta meta = metas.get(u.getId());
            if (meta == null) continue;
            int score = 0;
            if (!q.isEmpty()) {
                String uname = meta.username() != null ? meta.username().toLowerCase(Locale.ROOT) : "";
                String phoneLower = meta.phone().toLowerCase(Locale.ROOT);
                String phoneDigits = digitsOnly(meta.phone());
                String nameLower = meta.name().toLowerCase(Locale.ROOT);
                String subLower = meta.subtitle() != null ? meta.subtitle().toLowerCase(Locale.ROOT) : "";

                if (!qNoAt.isEmpty() && uname.equals(qNoAt)) {
                    score = 100;
                } else if (qDigits.length() >= 7 && (phoneDigits.equals(qDigits) || phoneDigits.endsWith(qDigits))) {
                    score = 95;
                } else if (!qNoAt.isEmpty() && uname.startsWith(qNoAt)) {
                    score = 80;
                } else if (!qNoAt.isEmpty() && uname.contains(qNoAt)) {
                    score = 65;
                } else if (qDigits.length() >= 4 && phoneDigits.contains(qDigits)) {
                    score = 60;
                } else if (phoneLower.contains(q)) {
                    score = 55;
                } else if (nameLower.contains(qNoAt.isEmpty() ? q : qNoAt)) {
                    score = 45;
                } else if (subLower.contains(qNoAt.isEmpty() ? q : qNoAt)) {
                    score = 30;
                } else {
                    continue;
                }
            }
            matched.add(new ScoredContact(score, toContactDto(u, meta)));
        }

        matched.sort(Comparator.comparingInt(ScoredContact::score).reversed()
                .thenComparing(sc -> sc.dto().fullName(), String.CASE_INSENSITIVE_ORDER));
        return matched.stream().limit(40).map(ScoredContact::dto).toList();
    }

    /** Matches a user's device phone-book numbers against registered active accounts on Ishchi. */
    @Transactional
    public List<ChatContactDto> matchContacts(User currentUser, List<String> rawPhones) {
        touchLastSeen(currentUser);
        if (rawPhones == null || rawPhones.isEmpty()) return List.of();

        Set<String> normalized = new LinkedHashSet<>();
        for (String raw : rawPhones) {
            if (raw == null || raw.isBlank()) continue;
            addNormalizedPhoneVariants(raw, normalized);
        }
        if (normalized.isEmpty()) return List.of();

        List<User> users = userRepository.findByPhoneInAndActiveTrue(normalized).stream()
                .filter(u -> u.isVerified() && !u.getId().equals(currentUser.getId()) && u.getRole() != Role.ADMIN)
                .toList();
        if (users.isEmpty()) return List.of();

        Map<Long, PeerMeta> metas = resolvePeerMetas(users);
        return users.stream()
                .map(u -> toContactDto(u, metas.getOrDefault(u.getId(),
                        new PeerMeta(u.getPhone(), u.getUsername(), u.getPhone(), null, u.getRole().name(), "", null))))
                .sorted(Comparator.comparing(ChatContactDto::fullName, String.CASE_INSENSITIVE_ORDER))
                .toList();
    }

    @Transactional
    public ChatPeerProfileDto getPeerProfile(User currentUser, Long peerUserId) {
        touchLastSeen(currentUser);
        User peer = userRepository.findById(peerUserId)
                .orElseThrow(() -> ApiException.notFound("Foydalanuvchi topilmadi"));
        if (!peer.isActive()) {
            throw ApiException.notFound("Foydalanuvchi topilmadi");
        }
        WorkerProfile wp = workerProfileRepository.findByUserId(peer.getId()).orElse(null);
        EmployerProfile ep = employerProfileRepository.findByUserId(peer.getId()).orElse(null);

        String fullName = peer.getPhone();
        String avatarUrl = null;
        String regionName = null;
        String districtName = null;
        String about = null;
        Integer exp = null;
        boolean verified = false;
        Double ratingAvg = null;
        Integer ratingCount = 0;
        List<String> professions = List.of();

        if (peer.getRole() == Role.WORKER && wp != null) {
            fullName = (wp.getFirstName() + " " + wp.getLastName()).trim();
            avatarUrl = wp.getAvatarUrl();
            regionName = wp.getRegion() != null ? wp.getRegion().getName() : null;
            districtName = wp.getDistrict() != null ? wp.getDistrict().getName() : null;
            about = wp.getAbout();
            exp = wp.getExperienceYears();
            verified = wp.isVerified();
            ratingAvg = wp.getRatingAverage();
            ratingCount = wp.getRatingCount();
            professions = wp.getProfessions().stream().map(p -> p.getName()).sorted().toList();
        } else if (ep != null) {
            fullName = (ep.getFirstName() + " " + ep.getLastName()).trim();
            avatarUrl = ep.getAvatarUrl();
            regionName = ep.getRegion() != null ? ep.getRegion().getName() : null;
            districtName = ep.getDistrict() != null ? ep.getDistrict().getName() : null;
            about = ep.getAbout();
            verified = ep.isVerified();
            ratingAvg = ep.getRatingAverage();
            ratingCount = ep.getRatingCount();
        } else if (wp != null) {
            fullName = (wp.getFirstName() + " " + wp.getLastName()).trim();
            avatarUrl = wp.getAvatarUrl();
            regionName = wp.getRegion() != null ? wp.getRegion().getName() : null;
            districtName = wp.getDistrict() != null ? wp.getDistrict().getName() : null;
            about = wp.getAbout();
            exp = wp.getExperienceYears();
            verified = wp.isVerified();
            ratingAvg = wp.getRatingAverage();
            ratingCount = wp.getRatingCount();
            professions = wp.getProfessions().stream().map(p -> p.getName()).sorted().toList();
        }

        return new ChatPeerProfileDto(
                peer.getId(),
                fullName,
                peer.getUsername(),
                peer.isHidePhoneInSearch() ? maskPhone(peer.getPhone()) : peer.getPhone(),
                avatarUrl,
                peer.getRole().name(),
                regionName,
                districtName,
                about,
                exp,
                verified,
                ratingAvg,
                ratingCount,
                professions,
                wp != null ? wp.getId() : null,
                isOnline(peer),
                effectiveLastSeen(peer)
        );
    }

    private ChatContactDto toContactDto(User u, PeerMeta meta) {
        return new ChatContactDto(
                u.getId(),
                meta.name(),
                meta.username(),
                u.isHidePhoneInSearch() ? maskPhone(meta.phone()) : meta.phone(),
                meta.avatarUrl(),
                meta.roleLabel(),
                meta.subtitle(),
                isOnline(u),
                effectiveLastSeen(u),
                meta.workerProfileId()
        );
    }

    private static String maskPhone(String phone) {
        if (phone == null || phone.length() < 6) return "Yashirilgan";
        return phone.substring(0, 4) + " ** *** ** " + phone.substring(phone.length() - 2);
    }

    private static String digitsOnly(String input) {
        if (input == null) return "";
        StringBuilder sb = new StringBuilder(input.length());
        for (int i = 0; i < input.length(); i++) {
            char c = input.charAt(i);
            if (Character.isDigit(c)) sb.append(c);
        }
        return sb.toString();
    }

    static void addNormalizedPhoneVariants(String raw, Set<String> out) {
        String digits = digitsOnly(raw);
        if (digits.length() < 7) return;
        if (digits.length() == 9) {
            out.add("+998" + digits);
        } else if (digits.length() == 10 && digits.startsWith("0")) {
            out.add("+998" + digits.substring(1));
        } else if (digits.length() == 12 && digits.startsWith("998")) {
            out.add("+" + digits);
        } else {
            out.add("+" + digits);
        }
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
        } else if (req.peerUsername() != null && !req.peerUsername().isBlank() && targetUserId == null) {
            String uname = req.peerUsername().trim();
            if (uname.startsWith("@")) uname = uname.substring(1).trim();
            User byUsername = userRepository.findByUsernameIgnoreCase(uname)
                    .orElseThrow(() -> ApiException.notFound("Bunday nick egasi topilmadi"));
            targetUserId = byUsername.getId();
        } else if (req.peerPhone() != null && !req.peerPhone().isBlank() && targetUserId == null) {
            Set<String> variants = new LinkedHashSet<>();
            addNormalizedPhoneVariants(req.peerPhone(), variants);
            variants.add(req.peerPhone().trim());
            targetUserId = userRepository.findByPhoneInAndActiveTrue(variants).stream()
                    .findFirst()
                    .map(User::getId)
                    .orElseThrow(() -> ApiException.notFound("Bu telefon raqamdagi foydalanuvchi topilmadi"));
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
                new PeerMeta(peer.getPhone(), peer.getUsername(), peer.getPhone(), null, peer.getRole().name(), "", null));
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
                new PeerMeta(peer.getPhone(), peer.getUsername(), peer.getPhone(), null, peer.getRole().name(), "", null));
        ChatMessage lastMsg = messageRepository.findTopByThreadIdOrderByCreatedAtDescIdDesc(thread.getId()).orElse(null);
        long unread = messageRepository.countByThreadIdAndSenderIdNotAndReadFalseAndDeletedFalse(
                thread.getId(), currentUser.getId());
        return toThreadDto(thread, currentUser.getId(), meta, lastMsg, unread);
    }

    @Transactional
    public List<ChatMessageDto> getMessages(User currentUser, Long threadId, int page, int size) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        int updated = messageRepository.markThreadMessagesRead(thread.getId(), currentUser.getId());
        if (updated > 0 && chatPresenceService != null) {
            chatPresenceService.pushReadReceiptAfterCommit(
                    thread.getId(),
                    thread.peerOf(currentUser.getId()).getId(),
                    currentUser.getId()
            );
        }

        List<ChatMessage> list = new ArrayList<>(messageRepository.findByThreadOrderByCreatedDesc(
                thread.getId(), PageRequest.of(page, Math.min(size, 200))));
        java.util.Collections.reverse(list);
        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        User peer = thread.peerOf(currentUser.getId());
        String peerName = metas.containsKey(peer.getId()) ? metas.get(peer.getId()).name() : null;
        if (notificationService != null) {
            notificationService.clearChatNotificationsForThread(currentUser.getId(), thread.getId(), peerName);
        }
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

        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        notifyPeer(currentUser, thread, m, metas);
        walletService.recordDailyActivityBonus(currentUser);
        walletService.awardChatBonus(currentUser);

        Map<Long, String> names = new HashMap<>();
        metas.forEach((k, v) -> names.put(k, v.name()));
        ChatMessageDto dto = toMessageDto(m, currentUser.getId(), names);
        if (chatPresenceService != null) {
            User peer = thread.peerOf(currentUser.getId());
            ChatMessageDto peerDto = toMessageDto(m, peer.getId(), names);
            chatPresenceService.pushMessageAfterCommit(thread.getId(), currentUser.getId(), dto, peer.getId(), peerDto);
        }
        return dto;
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

        Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(thread.getUser1(), thread.getUser2()));
        notifyPeer(currentUser, thread, m, metas);
        walletService.recordDailyActivityBonus(currentUser);
        walletService.awardChatBonus(currentUser);

        Map<Long, String> names = new HashMap<>();
        metas.forEach((k, v) -> names.put(k, v.name()));
        ChatMessageDto dto = toMessageDto(m, currentUser.getId(), names);
        if (chatPresenceService != null) {
            User peer = thread.peerOf(currentUser.getId());
            ChatMessageDto peerDto = toMessageDto(m, peer.getId(), names);
            chatPresenceService.pushMessageAfterCommit(thread.getId(), currentUser.getId(), dto, peer.getId(), peerDto);
        }
        return dto;
    }

    private void notifyPeer(User sender, ChatThread thread, ChatMessage msg, Map<Long, PeerMeta> preResolvedMetas) {
        try {
            User peer = thread.peerOf(sender.getId());
            Map<Long, PeerMeta> metas = preResolvedMetas != null
                    ? preResolvedMetas
                    : resolvePeerMetas(List.of(sender));
            String senderName = metas.getOrDefault(sender.getId(),
                    new PeerMeta(sender.getPhone(), sender.getUsername(), sender.getPhone(), null, sender.getRole().name(), "", null)).name();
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
        ChatMessageDto dto = toMessageDto(m, currentUser.getId(), names);
        if (chatPresenceService != null) {
            User peer = thread.peerOf(currentUser.getId());
            ChatMessageDto peerDto = toMessageDto(m, peer.getId(), names);
            chatPresenceService.pushMessageUpdatedAfterCommit(thread.getId(), currentUser.getId(), dto, peer.getId(), peerDto);
        }
        return dto;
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
        ChatMessageDto dto = toMessageDto(m, currentUser.getId(), names);
        if (chatPresenceService != null) {
            User peer = thread.peerOf(currentUser.getId());
            ChatMessageDto peerDto = toMessageDto(m, peer.getId(), names);
            chatPresenceService.pushMessageUpdatedAfterCommit(thread.getId(), currentUser.getId(), dto, peer.getId(), peerDto);
        }
        return dto;
    }

    @Transactional
    public void markThreadRead(User currentUser, Long threadId) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        User peer = thread.peerOf(currentUser.getId());
        int updated = messageRepository.markThreadMessagesRead(threadId, currentUser.getId());
        if (updated > 0 && chatPresenceService != null) {
            chatPresenceService.pushReadReceiptAfterCommit(
                    threadId,
                    peer.getId(),
                    currentUser.getId()
            );
        }
        if (notificationService != null) {
            Map<Long, PeerMeta> metas = resolvePeerMetas(List.of(peer));
            String peerName = metas.containsKey(peer.getId()) ? metas.get(peer.getId()).name() : null;
            notificationService.clearChatNotificationsForThread(currentUser.getId(), threadId, peerName);
        }
    }

    @Transactional
    public void setTyping(User currentUser, Long threadId, boolean typing) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        if (chatPresenceService != null) {
            User peer = thread.peerOf(currentUser.getId());
            chatPresenceService.setTyping(threadId, currentUser.getId(), peer.getId(), typing);
        }
    }

    @Transactional
    public void setPresence(User currentUser, boolean online) {
        if (chatPresenceService != null) {
            chatPresenceService.setExplicitPresence(currentUser.getId(), online);
        } else if (online) {
            touchLastSeen(currentUser);
        }
    }

    @Transactional
    public void markAllRead(User currentUser) {
        touchLastSeen(currentUser);
        messageRepository.markAllMessagesReadForUser(currentUser.getId());
        if (notificationService != null) {
            notificationService.clearAllChatNotifications(currentUser.getId());
        }
    }

    @Transactional
    public void toggleArchive(User currentUser, Long threadId) {
        touchLastSeen(currentUser);
        ChatThread thread = requireParticipant(threadId, currentUser.getId());
        thread.setArchivedFor(currentUser.getId(), !thread.isArchivedFor(currentUser.getId()));
        threadRepository.save(thread);
    }
}
