package uz.ishchi.app.chat.dto;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.List;

public record MatchContactsRequest(
        @NotNull @Size(max = 1000) List<String> phones
) {}
