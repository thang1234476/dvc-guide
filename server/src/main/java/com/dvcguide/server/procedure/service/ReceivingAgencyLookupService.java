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
    private final LocalAgencyResolver localAgencies;
    private final String providerName;

    public ReceivingAgencyLookupService(ProcedureService procedures, EntityManager db,
            List<ReceivingAgencyProvider> providers, LocalAgencyResolver localAgencies,
            @Value("${integration.agency-lookup.provider:database}") String providerName) {
        this.procedures = procedures;
        this.db = db;
        this.providers = List.copyOf(providers);
        this.localAgencies = localAgencies;
        this.providerName = providerName;
    }

    public record Result(int procedureId, int localityId, String localityName, String source,
            String status, String message, List<ProcedureDetail.Agency> agencies) {
    }

    // Ghi được (không readOnly): lần tra đầu tiên tạo cơ quan địa phương theo mẫu.
    @Transactional
    public Result find(int procedureId, int localityId) {
        procedures.findPublished(procedureId);
        Locality locality = db.find(Locality.class, localityId);
        if (locality == null)
            throw new ResourceNotFoundException("Không tìm thấy địa phương đã chọn.");
        var provider = providers.stream().filter(p -> p.name().equals(providerName)).findFirst()
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                        "Nguồn tra cứu địa chỉ chưa được cấu hình. Hiện chỉ hỗ trợ AGENCY_LOOKUP_PROVIDER=database."));

        var agencies = new ArrayList<>(provider.find(procedureId, scope(locality)));
        var local = localAgencies.resolve(procedureId, locality);
        var seen = new HashSet<Integer>();
        agencies.forEach(a -> seen.add(a.id()));
        local.agencies().stream().filter(a -> seen.add(a.id())).forEach(agencies::add);

        String message;
        if (agencies.isEmpty()) {
            message = local.needsCommune()
                    ? "Thủ tục này do cơ quan cấp xã tiếp nhận. Hãy chọn xã/phường cụ thể."
                    : "Chưa có thông tin nơi tiếp nhận cho thủ tục trong khu vực đã chọn.";
        } else {
            message = local.agencies().isEmpty()
                    ? "Nơi tiếp nhận lấy từ danh sách cơ quan liên kết với thủ tục; một số cơ quan chưa có "
                            + "địa chỉ cụ thể, hãy xác nhận với cơ quan trước khi đến."
                    : "Cơ quan cấp địa phương được ghép tên theo mẫu và chưa kiểm chứng địa chỉ; "
                            + "hãy xác nhận với cơ quan trước khi đến."
                            + (local.needsCommune() ? " Chọn xã/phường cụ thể để xem thêm cơ quan cấp xã." : "");
        }
        return new Result(procedureId, localityId, locality.getTen(), provider.name(),
                agencies.isEmpty() ? "no_data" : "found", message, agencies);
    }

    /** Chính nó, tỉnh cha (nếu là xã) và các đơn vị con trực tiếp (nếu là tỉnh). */
    private Set<Integer> scope(Locality locality) {
        var ids = new LinkedHashSet<Integer>();
        ids.add(locality.getId());
        Integer parent = locality.getParentId();
        while (parent != null && ids.add(parent)) {
            Locality p = db.find(Locality.class, parent);
            parent = p == null ? null : p.getParentId();
        }
        ids.addAll(db.createQuery("select l.id from Locality l where l.parentId = :id", Integer.class)
                .setParameter("id", locality.getId()).getResultList());
        return ids;
    }
}