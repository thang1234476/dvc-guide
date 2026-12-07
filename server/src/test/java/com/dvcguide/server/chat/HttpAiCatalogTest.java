package com.dvcguide.server.chat;

import com.dvcguide.server.config.ApplicationConfig;
import com.dvcguide.server.integration.ai.*;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;

import java.util.List;

import static org.assertj.core.api.Assertions.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.*;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

class HttpAiCatalogTest {
    @Test
    void sendsPrivateKeyAndAcceptsMatchingGlobalRagVersions() {
        var builder = RestClient.builder().baseUrl("http://ai.test");
        var server = MockRestServiceServer.bindTo(builder).build();
        var config = config();
        var client = new HttpAiServiceClient(builder.build(), config);
        String payload = answer(2).replace("\"source_versions\":", "\"forms\":[{\"ten\":\"Tờ khai\",\"url\":\"https://example.test/form.pdf\"}],\"source_versions\":");
        server.expect(requestTo("http://ai.test/api/v1/rag/query")).andExpect(header("X-API-Key", "test-private-key"))
                .andRespond(withSuccess(payload, MediaType.APPLICATION_JSON));
        var query = new AiServiceClient.Query("Lệ phí?", List.of(), List.of(), List.of(new AiServiceClient.Version(1, "CODE", 2)));
        var result = client.query(query);
        assertThat(result.sourceCodes()).containsExactly("CODE");
        assertThat(result.forms().get(0).name()).isEqualTo("Tờ khai");
        server.verify();
    }

    @Test
    void rejectsAnOutdatedVersionEvenWhenItsCodeIsStillPublished() {
        var builder = RestClient.builder().baseUrl("http://ai.test");
        var server = MockRestServiceServer.bindTo(builder).build();
        var client = new HttpAiServiceClient(builder.build(), config());
        server.expect(requestTo("http://ai.test/api/v1/rag/query")).andRespond(withSuccess(answer(1), MediaType.APPLICATION_JSON));
        var query = new AiServiceClient.Query("Lệ phí?", List.of(), List.of(), List.of(new AiServiceClient.Version(1, "CODE", 2)));
        assertThatThrownBy(() -> client.query(query)).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
    }

    @Test
    void pinnedQueriesAlsoRejectStaleVersions() {
        var builder = RestClient.builder().baseUrl("http://ai.test");
        var server = MockRestServiceServer.bindTo(builder).build();
        var client = new HttpAiServiceClient(builder.build(), config());
        server.expect(requestTo("http://ai.test/api/v1/rag/query")).andRespond(withSuccess(answer(1), MediaType.APPLICATION_JSON));
        var query = new AiServiceClient.Query("Lệ phí?", List.of(new AiServiceClient.Source(1, "CODE", "Tên", "Nội dung", 2)),
                List.of(), List.of(new AiServiceClient.Version(1, "CODE", 2)));
        assertThatThrownBy(() -> client.query(query)).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
    }

    @Test
    void rejectsReferencesOutsideThePublishedCatalog() {
        var builder = RestClient.builder().baseUrl("http://ai.test");
        var server = MockRestServiceServer.bindTo(builder).build();
        var client = new HttpAiServiceClient(builder.build(), config());
        String invalid = answer(2).replace("\"source_versions\":", "\"options\":[{\"ma\":\"UNKNOWN\",\"ten\":\"Bịa\"}],\"source_versions\":");
        server.expect(requestTo("http://ai.test/api/v1/rag/query")).andRespond(withSuccess(invalid, MediaType.APPLICATION_JSON));
        var query = new AiServiceClient.Query("Hỏi?", List.of(), List.of(), List.of(new AiServiceClient.Version(1, "CODE", 2)));
        assertThatThrownBy(() -> client.query(query)).isInstanceOf(org.springframework.web.server.ResponseStatusException.class);
    }

    private ApplicationConfig config() {
        var config = new ApplicationConfig(); config.setBaseUrl("http://ai.test"); config.setApiKey("test-private-key"); return config;
    }

    @Test
    void distinguishesIncompleteAnswersFromNetworkFailuresWithoutLeakingUpstreamText() {
        var builder = RestClient.builder().baseUrl("http://ai.test");
        var server = MockRestServiceServer.bindTo(builder).build();
        var client = new HttpAiServiceClient(builder.build(), config());
        server.expect(requestTo("http://ai.test/api/v1/rag/query")).andRespond(
                org.springframework.test.web.client.response.MockRestResponseCreators.withStatus(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE)
                        .contentType(MediaType.APPLICATION_JSON).body("{\"code\":\"ANSWER_TOO_LONG\",\"detail\":\"private prompt must not leak\"}"));
        var query = new AiServiceClient.Query("Hỏi?", List.of(), List.of(), List.of());
        assertThatThrownBy(() -> client.query(query))
                .isInstanceOfSatisfying(org.springframework.web.server.ResponseStatusException.class, error -> {
                    assertThat(error.getStatusCode().value()).isEqualTo(503);
                    assertThat(error.getReason()).contains("vượt giới hạn độ dài").doesNotContain("private prompt");
                });
    }

    @Test
    void contextOverflowIsActionableAndUnknownUpstreamErrorsStayGeneric() {
        var builder = RestClient.builder().baseUrl("http://ai.test");
        var server = MockRestServiceServer.bindTo(builder).build();
        var client = new HttpAiServiceClient(builder.build(), config());
        server.expect(requestTo("http://ai.test/api/v1/rag/query")).andRespond(
                org.springframework.test.web.client.response.MockRestResponseCreators.withStatus(org.springframework.http.HttpStatus.UNPROCESSABLE_ENTITY)
                        .contentType(MediaType.APPLICATION_JSON).body("{\"code\":\"CONTEXT_TOO_LONG\"}"));
        server.expect(requestTo("http://ai.test/api/v1/rag/query")).andRespond(
                org.springframework.test.web.client.response.MockRestResponseCreators.withStatus(org.springframework.http.HttpStatus.SERVICE_UNAVAILABLE)
                        .contentType(MediaType.APPLICATION_JSON).body("{\"detail\":\"private infrastructure error\"}"));
        var query = new AiServiceClient.Query("Hỏi?", List.of(), List.of(), List.of());
        assertThatThrownBy(() -> client.query(query)).isInstanceOfSatisfying(
                org.springframework.web.server.ResponseStatusException.class, error -> assertThat(error.getStatusCode().value()).isEqualTo(422));
        assertThatThrownBy(() -> client.query(query)).isInstanceOfSatisfying(
                org.springframework.web.server.ResponseStatusException.class, error -> assertThat(error.getReason()).doesNotContain("private infrastructure"));
    }
    private String answer(int version) {
        return "{\"answer\":\"Lệ phí 1000 VND\",\"source_codes\":[\"CODE\"],\"how\":\"answered\",\"latency_ms\":1,\"model\":\"test\","
                + "\"source_versions\":[{\"procedure_id\":1,\"code\":\"CODE\",\"version\":" + version + "}]}";
    }
}
