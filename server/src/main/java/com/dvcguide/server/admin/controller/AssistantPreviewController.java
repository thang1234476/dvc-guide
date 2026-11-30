package com.dvcguide.server.admin.controller;

import com.dvcguide.server.chat.dto.ConversationDtos.AssistantData;
import com.dvcguide.server.chat.service.AssistantPresentation;
import com.dvcguide.server.chat.service.AssistantQueryService;
import com.dvcguide.server.common.model.AnswerStatus;
import com.dvcguide.server.common.response.ApiResponse;
import com.dvcguide.server.integration.ai.AiServiceClient;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/v1/admin/assistant")
@RequiredArgsConstructor
public class AssistantPreviewController {
    private final AssistantQueryService assistant;
    private final AssistantPresentation presentation;

    public record Turn(@Pattern(regexp = "user|assistant") @NotBlank String role,
                       @NotBlank @Size(max = 12000) String content,
                       @Size(max = 3) List<@NotBlank @Size(max = 50) String> sources) {}
    public record Question(@NotBlank @Size(max = 2000) String question, @Positive Integer procedureId,
                           @Size(max = 6) List<@NotNull @Valid Turn> history) {}
    public record Reply(String answer, List<String> sourceCodes, AnswerStatus answerStatus,
                        Integer latencyMs, String model, AssistantData assistant) {}

    @PostMapping("/query")
    public ApiResponse<Reply> query(@Valid @RequestBody Question body) {
        var history = body.history() == null ? List.<AiServiceClient.Turn>of() : body.history().stream()
                .map(t -> new AiServiceClient.Turn(t.role(), t.content(), t.sources() == null ? List.of() : t.sources())).toList();
        var answer = assistant.ask(body.procedureId(), body.question(), history);
        return ApiResponse.success(new Reply(answer.answer(), answer.sourceCodes(), answer.how(), answer.latencyMs(),
                answer.model(), presentation.present(answer)));
    }
}
