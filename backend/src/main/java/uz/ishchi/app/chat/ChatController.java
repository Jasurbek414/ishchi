package uz.ishchi.app.chat;

import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;
import uz.ishchi.app.chat.dto.*;
import uz.ishchi.app.security.UserPrincipal;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/chats")
@RequiredArgsConstructor
public class ChatController {

    private final ChatService chatService;

    @GetMapping("/threads")
    public List<ChatThreadDto> listThreads(@AuthenticationPrincipal UserPrincipal principal) {
        return chatService.listThreads(principal.getUser());
    }

    @GetMapping("/unread-count")
    public Map<String, Long> unreadCount(@AuthenticationPrincipal UserPrincipal principal) {
        return Map.of("unreadCount", chatService.getUnreadTotal(principal.getUser()));
    }

    @GetMapping("/contacts")
    public List<ChatContactDto> searchContacts(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestParam(name = "q", required = false, defaultValue = "") String query) {
        return chatService.searchContacts(principal.getUser(), query);
    }

    @PostMapping("/contacts/match")
    public List<ChatContactDto> matchContacts(
            @AuthenticationPrincipal UserPrincipal principal,
            @Valid @RequestBody MatchContactsRequest request) {
        return chatService.matchContacts(principal.getUser(), request.phones());
    }

    @GetMapping("/users/{userId}/profile")
    public ChatPeerProfileDto getPeerProfile(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long userId) {
        return chatService.getPeerProfile(principal.getUser(), userId);
    }

    @PostMapping("/threads/open")
    public ChatThreadDto openThread(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestBody OpenThreadRequest request) {
        return chatService.openThread(principal.getUser(), request);
    }

    @GetMapping("/threads/{threadId}")
    public ChatThreadDto getThread(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long threadId) {
        return chatService.getThreadDetails(principal.getUser(), threadId);
    }

    @PostMapping("/threads/{threadId}/read")
    public void markRead(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long threadId) {
        chatService.markThreadRead(principal.getUser(), threadId);
    }

    @PostMapping("/read-all")
    public void markAllRead(@AuthenticationPrincipal UserPrincipal principal) {
        chatService.markAllRead(principal.getUser());
    }

    @PostMapping("/threads/{threadId}/archive")
    public void toggleArchive(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long threadId) {
        chatService.toggleArchive(principal.getUser(), threadId);
    }

    @PostMapping("/threads/{threadId}/typing")
    public void setTyping(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long threadId,
            @RequestBody TypingRequest request) {
        chatService.setTyping(principal.getUser(), threadId, request != null && request.typing());
    }

    @PostMapping("/presence")
    public void setPresence(
            @AuthenticationPrincipal UserPrincipal principal,
            @RequestBody PresenceRequest request) {
        chatService.setPresence(principal.getUser(), request != null && request.online());
    }

    @GetMapping("/threads/{threadId}/messages")
    public List<ChatMessageDto> getMessages(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long threadId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "100") int size) {
        return chatService.getMessages(principal.getUser(), threadId, page, size);
    }

    @PostMapping("/threads/{threadId}/messages")
    public ChatMessageDto sendMessage(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long threadId,
            @RequestBody SendMessageRequest request) {
        return chatService.sendMessage(principal.getUser(), threadId, request);
    }

    @PostMapping(value = "/threads/{threadId}/media", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public ChatMessageDto sendMedia(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long threadId,
            @RequestParam("file") MultipartFile file,
            @RequestParam(required = false) String caption,
            @RequestParam(required = false) Long replyToId) {
        return chatService.sendImageMessage(principal.getUser(), threadId, file, caption, replyToId);
    }

    @PatchMapping("/messages/{messageId}")
    public ChatMessageDto editMessage(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long messageId,
            @Valid @RequestBody EditMessageRequest request) {
        return chatService.editMessage(principal.getUser(), messageId, request.text());
    }

    @DeleteMapping("/messages/{messageId}")
    public ChatMessageDto deleteMessage(
            @AuthenticationPrincipal UserPrincipal principal,
            @PathVariable Long messageId) {
        return chatService.deleteMessage(principal.getUser(), messageId);
    }
}
