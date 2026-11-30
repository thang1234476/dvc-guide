package com.dvcguide.server.chat;

import com.dvcguide.server.account.service.AccountService;
import com.dvcguide.server.admin.entity.Administrator;
import com.dvcguide.server.admin.repository.AdministratorRepository;
import com.dvcguide.server.admin.repository.RagSyncJobRepository;
import com.dvcguide.server.chat.service.AssistantPresentation;
import com.dvcguide.server.common.model.*;
import com.dvcguide.server.integration.ai.AiServiceClient;
import com.dvcguide.server.procedure.entity.Procedure;
import com.dvcguide.server.procedure.repository.ProcedureRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import java.util.*;
import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.BDDMockito.given;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.httpBasic;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:assistant;DB_CLOSE_DELAY=-1;MODE=MySQL")
@AutoConfigureMockMvc
@ActiveProfiles("test")
class AssistantIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired AccountService accounts;
    @Autowired AdministratorRepository admins;
    @Autowired PasswordEncoder passwords;
    @Autowired ProcedureRepository procedures;
    @Autowired RagSyncJobRepository jobs;
    @Autowired AssistantPresentation presentation;
    @MockBean AiServiceClient ai;

    @Test
    void adminPreviewUsesCanonicalDetailLinksAndFiltersUnsafeFormUrls() throws Exception {
        var row = procedure(ProcedureStatus.dang_dung);
        given(ai.query(any())).willReturn(answer(row));
        mvc.perform(post("/api/v1/admin/assistant/query").contentType(MediaType.APPLICATION_JSON)
                .content("{\"question\":\"Cần giấy tờ gì?\"}")).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/admin/assistant/query").with(httpBasic(actor(), "admin-test-password-123"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"question\":\"Cần giấy tờ gì?\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.assistant.answerScope").value("overview"))
                .andExpect(jsonPath("$.data.assistant.procedures[0].id").value(row.getId()))
                .andExpect(jsonPath("$.data.assistant.procedures[0].name").value(row.getTen()))
                .andExpect(jsonPath("$.data.assistant.procedures[0].detailUrl").value("/api/v1/procedures/" + row.getId()))
                .andExpect(jsonPath("$.data.assistant.forms.length()").value(1))
                .andExpect(jsonPath("$.data.assistant.forms[0].name").value("Mẫu an toàn"));
    }

    @Test
    void conversationPersistsMetadataAndReusesSourcesThenHidesRetiredDetailLinks() throws Exception {
        var row = procedure(ProcedureStatus.dang_dung);
        var token = "Bearer " + accounts.register(new AccountService.Registration(UUID.randomUUID()+"@example.test",
                "test-password-123", null, null)).session().token();
        var created = mvc.perform(post("/api/v1/conversations").header("Authorization", token)
                .contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isCreated()).andReturn().getResponse();
        String path = "/api/v1/conversations/" + json.readTree(created.getContentAsByteArray()).at("/data/id").asText() + "/messages";
        List<AiServiceClient.Query> captured = new ArrayList<>();
        given(ai.query(any())).willAnswer(call -> { captured.add(call.getArgument(0)); return answer(row); });
        for (int i=0; i<2; i++) mvc.perform(post(path).header("Authorization", token)
                .contentType(MediaType.APPLICATION_JSON).content("{\"content\":\"Cần chuẩn bị gì?\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.data.reply.assistant.procedures[0].code").value(row.getMaThuTuc()));
        assertThat(captured.get(1).history()).anySatisfy(turn -> {
            assertThat(turn.role()).isEqualTo("assistant"); assertThat(turn.sources()).containsExactly(row.getMaThuTuc());
        });
        mvc.perform(get(path).header("Authorization", token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].assistant.answerScope").value("overview"))
                .andExpect(jsonPath("$.data.items[0].assistant.procedures[0].id").value(row.getId()));
        row.setPhienBan(2); procedures.saveAndFlush(row);
        mvc.perform(get(path).header("Authorization", token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].assistant.detailsHint").value(org.hamcrest.Matchers.containsString("đã được cập nhật")));
        row.setTrangThai(ProcedureStatus.ngung); procedures.saveAndFlush(row);
        mvc.perform(get(path).header("Authorization", token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].assistant.procedures").isEmpty())
                .andExpect(jsonPath("$.data.items[0].assistant.forms").isEmpty());
        mvc.perform(get("/api/v1/procedures/" + row.getId())).andExpect(status().isNotFound());
    }

    @Test
    void syncAllQueuesPublishedAndDraftRowsBeyondTheVisiblePage() throws Exception {
        var rows = new ArrayList<Procedure>();
        for (int i=0; i<22; i++) rows.add(procedure(i%2==0 ? ProcedureStatus.dang_dung : ProcedureStatus.nhap));
        mvc.perform(post("/api/v1/admin/rag/sync-all").with(httpBasic(actor(), "admin-test-password-123")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.data").value(org.hamcrest.Matchers.containsString("thủ tục")));
        for (var row: rows) {
            var job = jobs.findById(row.getId()).orElseThrow();
            assertThat(job.getDesiredVersion()).isEqualTo(row.getPhienBan());
            assertThat(job.getStatus().name()).isEqualTo("PENDING");
        }
    }

    private Procedure procedure(ProcedureStatus state) {
        var p = new Procedure(); p.setMaThuTuc("TEST-"+UUID.randomUUID().toString().substring(0,12));
        p.setTen("Tên lấy từ database"); p.setTrangThai(state); return procedures.saveAndFlush(p);
    }
    private String actor() {
        var a = new Administrator(); a.setEmail(UUID.randomUUID()+"@example.test"); a.setVaiTro(AdminRole.admin);
        a.setMatKhauHash(passwords.encode("admin-test-password-123")); return admins.saveAndFlush(a).getEmail();
    }
    private AiServiceClient.Answer answer(Procedure p) {
        return new AiServiceClient.Answer("Tóm tắt giấy tờ", List.of(p.getMaThuTuc()), AnswerStatus.answered, 12, "test",
                List.of(new AiServiceClient.Version(p.getId(),p.getMaThuTuc(),p.getPhienBan())),
                "answered", "source_dossier_overview", "overview", "Xem chi tiết", List.of(), List.of(),
                List.of(new AiServiceClient.FormLink("Mẫu an toàn", "https://example.test/form.pdf"),
                        new AiServiceClient.FormLink("Mẫu không hợp lệ", "javascript:alert(1)")));
    }
}
