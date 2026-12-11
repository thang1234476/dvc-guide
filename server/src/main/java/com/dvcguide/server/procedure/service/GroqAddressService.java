package com.dvcguide.server.procedure.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.node.ObjectNode;
import jakarta.annotation.PreDestroy;
import jakarta.persistence.EntityManager;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.transaction.support.TransactionTemplate;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.LocalDate;
import java.util.Optional;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

/**
 * Gợi ý địa chỉ cơ quan bằng Groq (groq/compound có tìm kiếm web). Mặc định
 * TẮT.
 * Chạy nền sau khi giao dịch tra cứu commit; chỉ lưu khi có nguồn .gov.vn và độ
 * chắc chắn "cao".
 * Địa chỉ lưu với nguon_dia_chi='ai', da_kiem_chung=0 để app hiện cảnh báo.
 */
@Component
public class GroqAddressService {
    private static final Logger log = LoggerFactory.getLogger(GroqAddressService.class);
    private static final String ENDPOINT = "https://api.groq.com/openai/v1/chat/completions";
    private static final String SYSTEM_PROMPT = """
            Bạn tra cứu địa chỉ cơ quan hành chính Việt Nam bằng tìm kiếm web.
            Chỉ trả về MỘT đối tượng JSON, không thêm chữ nào khác, đúng dạng:
            {"dia_chi": chuỗi hoặc null, "nguon_url": chuỗi hoặc null, "do_chac_chan": "cao" hoặc "thap"}
            Quy tắc:
            - dia_chi là địa chỉ trụ sở nơi tiếp nhận hồ sơ của đúng cơ quan được hỏi, đúng khu vực được hỏi.
            - Chỉ điền khi một trang chính thống của nhà nước (tên miền .gov.vn) nêu rõ địa chỉ đó; nguon_url là trang đó.
            - Nếu không tìm được nguồn như vậy, hoặc đơn vị hành chính đã đổi tên hay sáp nhập khiến không chắc chắn,
              trả dia_chi = null, nguon_url = null, do_chac_chan = "thap".
            - Không đoán số nhà. Không nêu số điện thoại hay giờ làm việc.
            - Từ 01/7/2025 Việt Nam không còn cấp quận/huyện. Nếu nguồn còn ghi địa chỉ theo quận/huyện
              hoặc theo phường cũ trước sáp nhập thì coi là nguồn cũ: trả dia_chi = null.
            """;

    private record Suggestion(String address, String url) {
    }

    private final EntityManager db;
    private final TransactionTemplate tx;
    private final ObjectMapper mapper = new ObjectMapper();
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    private final ExecutorService pool = Executors.newFixedThreadPool(2, r -> {
        Thread t = new Thread(r, "groq-address");
        t.setDaemon(true);
        return t;
    });
    private final boolean enabled;
    private final String apiKey;
    private final String model;
    private final int dailyLimit;
    private int usedToday = 0;
    private LocalDate usageDay = LocalDate.now();

    public GroqAddressService(EntityManager db, PlatformTransactionManager tm,
            @Value("${AGENCY_AI_ENABLED:false}") boolean enabled,
            @Value("${GROQ_API_KEY:}") String apiKey,
            @Value("${GROQ_MODEL:openai/gpt-oss-120b}") String model,
            @Value("${AGENCY_AI_DAILY_LIMIT:300}") int dailyLimit) {
        this.db = db;
        this.tx = new TransactionTemplate(tm);
        this.enabled = enabled;
        this.apiKey = apiKey == null ? "" : apiKey.trim();
        this.model = model;
        this.dailyLimit = dailyLimit;
    }

    public boolean isEnabled() {
        return enabled && !apiKey.isBlank();
    }

    /**
     * Lên lịch chạy nền SAU KHI giao dịch hiện tại commit (để dòng co_quan đã tồn
     * tại).
     */
    public void requestFill(int agencyId, String agencyName, String area) {
        if (!isEnabled())
            return;
        Runnable submit = () -> pool.submit(() -> run(agencyId, agencyName, area));
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    submit.run();
                }
            });
        } else {
            submit.run();
        }
    }

    private void run(int agencyId, String agencyName, String area) {
        if (System.currentTimeMillis() < pausedUntil)
            return; // đang tạm dừng sau lỗi hạn mức
        try {
            if (!claim(agencyId))
                return;
            if (!takeBudget()) {
                release(agencyId);
                log.info("Groq address: hết hạn mức trong ngày, bỏ qua co_quan {}", agencyId);
                return;
            }
            Optional<Suggestion> s = ask(agencyName, area);
            if (s.isPresent()) {
                save(agencyId, s.get().address(), s.get().url());
                log.info("Groq address: đã lưu địa chỉ cho co_quan {} (nguồn {})", agencyId, s.get().url());
            } else {
                log.info("Groq address: không có kết quả đủ tin cậy cho co_quan {}", agencyId);
            }
        } catch (TransientGroqException e) {
            pausedUntil = System.currentTimeMillis() + 15 * 60 * 1000L;
            release(agencyId); // trả lại lượt thử để lần sau gọi lại
            log.warn("Groq address: tạm dừng 15 phút ({})", e.getMessage());
        } catch (Exception e) {
            log.warn("Groq address: lỗi khi xử lý co_quan {}: {}", agencyId, e.toString());
        }
    }

    private Optional<Suggestion> ask(String agencyName, String area) throws Exception {
        ObjectNode body = mapper.createObjectNode();
        body.put("model", model);
        body.put("temperature", 0);
        body.put("max_completion_tokens", 4096);
        body.put("tool_choice", "required");
        body.put("reasoning_effort", "low");
        body.putArray("tools").addObject().put("type", "browser_search");
        var messages = body.putArray("messages");
        messages.addObject().put("role", "system").put("content", SYSTEM_PROMPT);
        messages.addObject().put("role", "user")
                .put("content", "Cơ quan: " + agencyName + "\nKhu vực: " + area
                        + "\nTìm địa chỉ trụ sở / nơi tiếp nhận hồ sơ.");

        HttpRequest req = HttpRequest.newBuilder(URI.create(ENDPOINT))
                .timeout(Duration.ofSeconds(90))
                .header("Authorization", "Bearer " + apiKey)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(body), StandardCharsets.UTF_8))
                .build();
        HttpResponse<String> res = http.send(req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (res.statusCode() == 429 || res.statusCode() >= 500) {
            throw new TransientGroqException("HTTP " + res.statusCode());
        }
        if (res.statusCode() != 200) {
            String b = res.body() == null ? "" : res.body();
            log.warn("Groq address: HTTP {} - {}", res.statusCode(), b.substring(0, Math.min(300, b.length())));
            return Optional.empty();
        }
        JsonNode root = mapper.readTree(res.body());
        log.info("Groq address: lượt này dùng {} token", root.path("usage").path("total_tokens").asInt(-1));
        String content = root.path("choices").path(0).path("message").path("content").asText("");
        int a = content.indexOf('{');
        int b = content.lastIndexOf('}');
        if (a < 0 || b <= a)
            return Optional.empty();
        JsonNode json = mapper.readTree(content.substring(a, b + 1));

        String address = json.path("dia_chi").isNull() ? null : json.path("dia_chi").asText(null);
        String url = json.path("nguon_url").isNull() ? null : json.path("nguon_url").asText(null);
        boolean confident = "cao".equalsIgnoreCase(json.path("do_chac_chan").asText(""));
        if (!confident || address == null || address.isBlank() || address.length() > 300)
            return Optional.empty();
        if (url == null || !isGovUrl(url))
            return Optional.empty();
        String low = address.toLowerCase(java.util.Locale.ROOT);
        if (low.contains("quận") || low.contains("huyện"))
            return Optional.empty();
        return Optional.of(new Suggestion(address.trim(), url));
    }

    static boolean isGovUrl(String url) {
        try {
            String host = URI.create(url.trim()).getHost();
            return host != null && (host.equals("gov.vn") || host.endsWith(".gov.vn"));
        } catch (Exception e) {
            return false;
        }
    }

    private boolean claim(int id) {
        Integer n = tx.execute(s -> db.createNativeQuery("""
                update co_quan set ai_thu_luc = now()
                where id = :id and (dia_chi is null or trim(dia_chi) = '')
                  and (ai_thu_luc is null or ai_thu_luc < now() - interval 7 day)
                """).setParameter("id", id).executeUpdate());
        return n != null && n > 0;
    }

    private void release(int id) {
        tx.executeWithoutResult(s -> db.createNativeQuery("update co_quan set ai_thu_luc = null where id = :id")
                .setParameter("id", id).executeUpdate());
    }

    private void save(int id, String address, String url) {
        tx.executeWithoutResult(s -> db.createNativeQuery("""
                update co_quan set dia_chi = :d, nguon_dia_chi = 'ai', da_kiem_chung = 0, ai_nguon_url = :u
                where id = :id and (dia_chi is null or trim(dia_chi) = '')
                """).setParameter("d", address).setParameter("u", url).setParameter("id", id).executeUpdate());
    }

    private synchronized boolean takeBudget() {
        LocalDate today = LocalDate.now();
        if (!today.equals(usageDay)) {
            usageDay = today;
            usedToday = 0;
        }
        if (usedToday >= dailyLimit)
            return false;
        usedToday++;
        return true;
    }

    private static class TransientGroqException extends RuntimeException {
        TransientGroqException(String message) {
            super(message);
        }
    }

    private volatile long pausedUntil = 0;

    @PreDestroy
    void shutdown() {
        pool.shutdownNow();
    }
}