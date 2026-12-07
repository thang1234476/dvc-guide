package com.dvcguide.server.chat.service;

import com.dvcguide.server.chat.dto.ConversationDtos.Exchange;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class ChatService {
    private final ConversationService conversations;
    private final AssistantQueryService assistant;

    public Exchange send(String userId, String id, String content) {
        return send(userId, id, content, null);
    }

    public Exchange send(String userId, String id, String content, Integer procedureId) {
        var snapshot = conversations.snapshot(userId, id);
        conversations.validateSelection(procedureId);
        var answer = assistant.ask(procedureId == null ? snapshot.procedureId() : procedureId, content, snapshot.history());
        return conversations.append(userId, id, snapshot, content.strip(), answer, procedureId);
    }
}
