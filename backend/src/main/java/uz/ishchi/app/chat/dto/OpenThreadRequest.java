package uz.ishchi.app.chat.dto;

public record OpenThreadRequest(
        Long peerUserId,
        Long workerId,
        Long employerId,
        Long jobId,
        String peerUsername,
        String peerPhone,
        String orderTitle,
        String category
) {}
