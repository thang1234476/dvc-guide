package com.dvcguide.server.chat.dto;

import com.dvcguide.server.chat.entity.Conversation;
import com.dvcguide.server.common.model.AnswerStatus;
import com.dvcguide.server.common.model.MessageRole;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.util.List;

public final class ConversationDtos {
    private ConversationDtos() {}

    public record Create(@Positive Integer procedureId, @Size(max = 500) String title) {}

    public record Send(@NotBlank @Size(max = 2000) String content, @Positive Integer procedureId) {
        public Send(String content) { this(content, null); }
    }

    public record Rate(@NotNull Boolean helpful, @Size(max = 1000) String notes) {}

    public record Summary(String id, Integer procedureId, String title, Instant createdAt, Instant updatedAt,
                          int messageCount, String lastMessage) {
        public static Summary from(Conversation conversation) {
            return from(conversation, 0, null);
        }

        public static Summary from(Conversation conversation, int messageCount, String lastMessage) {
            return new Summary(conversation.getId(), conversation.getThuTucId(), conversation.getTieuDe(),
                    conversation.getTaoLuc(), conversation.getCapNhatLuc(), messageCount, lastMessage);
        }
    }

    public record MessageView(long id, MessageRole role, String content, AnswerStatus answerStatus,
                              List<String> sourceCodes, Instant createdAt, RatingView rating, AssistantData assistant) {}

    public record ProcedureLink(int id, String code, String name, int version, String detailUrl, String agencyName) {}
    public record AssistantData(String state, String flow, String answerScope, String detailsHint,
                                List<ProcedureLink> procedures, List<ProcedureLink> options,
                                List<ProcedureLink> related, List<com.dvcguide.server.integration.ai.AiServiceClient.FormLink> forms) {}

    public record RatingView(boolean helpful, String notes) {}

    public record Exchange(MessageView question, MessageView reply) {}
}
