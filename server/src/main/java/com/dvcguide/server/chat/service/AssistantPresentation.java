package com.dvcguide.server.chat.service;

import com.dvcguide.server.chat.dto.ConversationDtos.*;
import com.dvcguide.server.common.model.AnswerStatus;
import com.dvcguide.server.common.model.ProcedureStatus;
import com.dvcguide.server.integration.ai.AiServiceClient;
import com.dvcguide.server.procedure.repository.ProcedureRepository;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.net.URI;
import java.util.List;

/** Detail links always come from current published database rows, never model text. */
@Service
@RequiredArgsConstructor
@Transactional(readOnly = true)
public class AssistantPresentation {
    private final ProcedureRepository procedures;
    private final ObjectMapper json;

    public AssistantData present(AiServiceClient.Answer answer) {
        return new AssistantData(answer.status() == null ? answer.how() == AnswerStatus.answered ? "answered" : "no_info" : answer.status(),
                answer.flow(), "overview".equals(answer.answerScope()) ? "overview" : "focused",
                answer.sourceCodes().isEmpty() ? null : "Mở Xem chi tiết để đọc dữ liệu đầy đủ của thủ tục.", links(answer.sourceCodes()),
                links(codes(answer.options())), links(codes(answer.related())), safeForms(answer.forms()));
    }

    public AssistantData restore(JsonNode stored, List<String> codes) {
        AssistantData data = null;
        if (stored != null && stored.isObject() && stored.has("answerScope")) {
            try { data = json.convertValue(stored, AssistantData.class); }
            catch (IllegalArgumentException ignored) { /* Older message parameter formats remain readable. */ }
        }
        if (data == null) return new AssistantData(null, null, "focused", null, links(codes), List.of(), List.of(), List.of());
        var current = links(codes);
        boolean changed = data.procedures() != null && data.procedures().stream().anyMatch(old -> current.stream()
                .anyMatch(now -> now.id() == old.id() && now.version() != old.version()));
        String hint = current.isEmpty() ? null : changed
                ? "Thủ tục đã được cập nhật sau câu trả lời này. Mở Xem chi tiết hoặc hỏi lại để nhận nội dung mới."
                : data.detailsHint();
        return new AssistantData(data.state(), data.flow(), data.answerScope(), hint, current,
                links(data.options() == null ? List.of() : data.options().stream().map(ProcedureLink::code).toList()),
                links(data.related() == null ? List.of() : data.related().stream().map(ProcedureLink::code).toList()),
                current.isEmpty() ? List.of() : safeForms(data.forms()));
    }

    public List<ProcedureLink> links(List<String> codes) {
        if (codes == null || codes.isEmpty()) return List.of();
        var rows = procedures.findByMaThuTucInAndTrangThai(codes, ProcedureStatus.dang_dung);
        return codes.stream().distinct().flatMap(code -> rows.stream().filter(p -> p.getMaThuTuc().equals(code))
                .map(p -> new ProcedureLink(p.getId(), code, p.getTen(), p.getPhienBan(), "/api/v1/procedures/" + p.getId(),
                        p.getCoQuanThucHienGoc() == null || p.getCoQuanThucHienGoc().isBlank()
                                ? null : p.getCoQuanThucHienGoc().strip()))).toList();
    }

    private List<String> codes(List<AiServiceClient.Reference> references) {
        return references == null ? List.of() : references.stream().map(AiServiceClient.Reference::code).toList();
    }

    private List<AiServiceClient.FormLink> safeForms(List<AiServiceClient.FormLink> forms) {
        return forms == null ? List.of() : forms.stream().filter(f -> {
            try { var uri = URI.create(f.url()); return uri.getHost() != null && ("https".equalsIgnoreCase(uri.getScheme()) || "http".equalsIgnoreCase(uri.getScheme())); }
            catch (RuntimeException error) { return false; }
        }).toList();
    }
}
