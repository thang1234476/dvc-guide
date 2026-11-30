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
        var snapshot = conversations.snapshot(userId, id);
        var answer = assistant.ask(snapshot.procedureId(), content, snapshot.history());
        return conversations.append(userId, id, snapshot, content.strip(), answer);
    }
}
