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

    @Test
    void selectedProcedureStaysInTheSameConversationAndGuidesNextTurn() throws Exception {
        var first = procedure(ProcedureStatus.dang_dung);
        var selected = procedure(ProcedureStatus.dang_dung);
        var token = "Bearer " + accounts.register(new AccountService.Registration(UUID.randomUUID()+"@example.test",
                "test-password-123", null, null)).session().token();
        var created = mvc.perform(post("/api/v1/conversations").header("Authorization", token)
                .contentType(MediaType.APPLICATION_JSON).content("{\"procedureId\":"+first.getId()+"}"))
                .andExpect(status().isCreated()).andReturn().getResponse();
        String path = "/api/v1/conversations/" + json.readTree(created.getContentAsByteArray()).at("/data/id").asText();
        var captured = new ArrayList<AiServiceClient.Query>();
        given(ai.query(any())).willAnswer(call -> { captured.add(call.getArgument(0)); return answer(selected); });
        mvc.perform(post(path+"/messages").header("Authorization",token).contentType(MediaType.APPLICATION_JSON)
                .content("{\"content\":\"Cần giấy tờ gì?\",\"procedureId\":"+selected.getId()+"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.data.reply.assistant.procedures[0].id").value(selected.getId()));
        mvc.perform(get(path).header("Authorization",token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.procedureId").value(selected.getId()));
        mvc.perform(post(path+"/messages").header("Authorization",token).contentType(MediaType.APPLICATION_JSON)
                .content("{\"content\":\"Còn lệ phí?\"}")).andExpect(status().isCreated());
        assertThat(captured).hasSize(2);
        for (var request: captured) assertThat(request.sources()).singleElement()
                .satisfies(source -> assertThat(source.procedureId()).isEqualTo(selected.getId()));
        assertThat(captured.get(1).history()).anySatisfy(turn -> assertThat(turn.sources()).contains(selected.getMaThuTuc()));
        selected.setTrangThai(ProcedureStatus.ngung); procedures.saveAndFlush(selected);
        mvc.perform(post(path+"/messages").header("Authorization",token).contentType(MediaType.APPLICATION_JSON)
                .content("{\"content\":\"Hỏi lại\",\"procedureId\":"+selected.getId()+"}"))
                .andExpect(status().isNotFound());
        mvc.perform(get(path+"/messages").header("Authorization",token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.totalElements").value(4));
    }

    @Test
    void failedSelectionDoesNotChangeConversationContextOrWriteMessages() throws Exception {
        var first = procedure(ProcedureStatus.dang_dung); var selected = procedure(ProcedureStatus.dang_dung);
        var token = "Bearer " + accounts.register(new AccountService.Registration(UUID.randomUUID()+"@example.test",
                "test-password-123", null, null)).session().token();
        var created = mvc.perform(post("/api/v1/conversations").header("Authorization",token)
                .contentType(MediaType.APPLICATION_JSON).content("{\"procedureId\":"+first.getId()+"}"))
                .andExpect(status().isCreated()).andReturn().getResponse();
        String path="/api/v1/conversations/"+json.readTree(created.getContentAsByteArray()).at("/data/id").asText();
        given(ai.query(any())).willThrow(new org.springframework.web.server.ResponseStatusException(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE));
        mvc.perform(post(path+"/messages").header("Authorization",token).contentType(MediaType.APPLICATION_JSON)
                .content("{\"content\":\"Cần giấy tờ gì?\",\"procedureId\":"+selected.getId()+"}"))
                .andExpect(status().isServiceUnavailable());
        mvc.perform(get(path).header("Authorization",token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.procedureId").value(first.getId()));
        mvc.perform(get(path+"/messages").header("Authorization",token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.totalElements").value(0));
    }

    @Test
    void sameNameChoicesExposeDatabaseAgenciesAndRefreshOldHistory() throws Exception {
        var local = procedure(ProcedureStatus.dang_dung);
        var province = procedure(ProcedureStatus.dang_dung);
        local.setTen("Cấp, cấp đổi, cấp lại thẻ căn cước");
        province.setTen(local.getTen());
        local.setCoQuanThucHienGoc("Công an cấp Xã");
        province.setCoQuanThucHienGoc("Công an cấp Tỉnh");
        procedures.saveAndFlush(local); procedures.saveAndFlush(province);
        var options = List.of(new AiServiceClient.Reference(local.getMaThuTuc(), "Tên cơ quan do AI tự viết"),
                new AiServiceClient.Reference(province.getMaThuTuc(), "Tên cơ quan do AI tự viết"));
        given(ai.query(any())).willReturn(new AiServiceClient.Answer("Bạn muốn xem thủ tục tại cơ quan nào?", List.of(),
                AnswerStatus.gate, 1, "test", List.of(), "need_choice", "choose", "focused", null, options, List.of(), List.of()));
        var token = "Bearer " + accounts.register(new AccountService.Registration(UUID.randomUUID()+"@example.test",
                "test-password-123", null, null)).session().token();
        var created = mvc.perform(post("/api/v1/conversations").header("Authorization", token)
                .contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isCreated()).andReturn().getResponse();
        String path = "/api/v1/conversations/" + json.readTree(created.getContentAsByteArray()).at("/data/id").asText() + "/messages";
        mvc.perform(post(path).header("Authorization", token).contentType(MediaType.APPLICATION_JSON)
                .content("{\"content\":\"Làm căn cước cần giấy tờ gì?\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.data.reply.assistant.options[0].name").value(local.getTen()))
                .andExpect(jsonPath("$.data.reply.assistant.options[0].agencyName").value("Công an cấp Xã"))
                .andExpect(jsonPath("$.data.reply.assistant.options[1].agencyName").value("Công an cấp Tỉnh"));
        local.setCoQuanThucHienGoc("Công an phường theo bản cập nhật"); procedures.saveAndFlush(local);
        mvc.perform(get(path).header("Authorization", token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].assistant.options[0].agencyName").value(local.getCoQuanThucHienGoc()));
        // Stored messages from before the additive field must remain readable.
        var old = json.valueToTree(presentation.present(answer(local)));
        ((com.fasterxml.jackson.databind.node.ObjectNode) old.at("/procedures/0")).remove("agencyName");
        assertThat(presentation.restore(old, List.of(local.getMaThuTuc())).procedures()).singleElement()
                .satisfies(link -> assertThat(link.agencyName()).isEqualTo(local.getCoQuanThucHienGoc()));
        local.setTrangThai(ProcedureStatus.ngung); procedures.saveAndFlush(local);
        mvc.perform(get(path).header("Authorization", token)).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.items[0].assistant.options.length()").value(1))
                .andExpect(jsonPath("$.data.items[0].assistant.options[0].code").value(province.getMaThuTuc()));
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
