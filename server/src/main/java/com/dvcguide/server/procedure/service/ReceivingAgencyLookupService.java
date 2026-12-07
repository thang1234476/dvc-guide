package com.dvcguide.server.procedure.service;

import com.dvcguide.server.catalog.entity.Locality;
import com.dvcguide.server.common.exception.ResourceNotFoundException;
import com.dvcguide.server.procedure.dto.ProcedureDetail;
import jakarta.persistence.EntityManager;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.*;

@Service
@Transactional(readOnly = true)
public class ReceivingAgencyLookupService {
    private final ProcedureService procedures;
    private final EntityManager db;
    private final List<ReceivingAgencyProvider> providers;
    private final String providerName;

    public ReceivingAgencyLookupService(ProcedureService procedures, EntityManager db,
            List<ReceivingAgencyProvider> providers,
            @Value("${integration.agency-lookup.provider:database}") String providerName) {
        this.procedures = procedures;
        this.db = db;
        this.providers = List.copyOf(providers);
        this.providerName = providerName;
    }

    public record Result(int procedureId, int localityId, String localityName, String source,
                         String status, String message, List<ProcedureDetail.Agency> agencies) {}

    public Result find(int procedureId, int localityId) {
        procedures.findPublished(procedureId);
        Locality locality = db.find(Locality.class, localityId);
        if (locality == null) throw new ResourceNotFoundException("Không tìm thấy địa phương đã chọn.");
        var provider = providers.stream().filter(p -> p.name().equals(providerName)).findFirst()
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                        "Nguồn tra cứu địa chỉ chưa được cấu hình. Hiện chỉ hỗ trợ AGENCY_LOOKUP_PROVIDER=database."));
        var agencies = provider.find(procedureId, descendants(localityId));
        return new Result(procedureId, localityId, locality.getTen(), provider.name(),
                agencies.isEmpty() ? "no_data" : "found",
                agencies.isEmpty()
                    ? "Chưa có địa chỉ nơi tiếp nhận cho thủ tục trong khu vực đã chọn. Chưa kích hoạt dịch vụ tìm địa chỉ bên ngoài."
                    : "Địa chỉ lấy từ danh sách cơ quan đã liên kết với thủ tục trong hệ thống; không xếp hạng theo khoảng cách.",
                agencies);
    }

    private Set<Integer> descendants(int root) {
        var children = new HashMap<Integer, List<Integer>>();
        for (var row : db.createQuery("select l from Locality l", Locality.class).getResultList()) {
            children.computeIfAbsent(row.getParentId(), ignored -> new ArrayList<>()).add(row.getId());
        }
        var result = new LinkedHashSet<Integer>();
        var pending = new ArrayDeque<Integer>();
        pending.add(root);
        while (!pending.isEmpty()) {
            int current = pending.remove();
            if (result.add(current)) pending.addAll(children.getOrDefault(current, List.of()));
        }
        return result;
    }
}
