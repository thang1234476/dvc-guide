package com.dvcguide.server.procedure.service;

import com.dvcguide.server.catalog.entity.Agency;
import com.dvcguide.server.procedure.dto.ProcedureDetail;
import jakarta.persistence.EntityManager;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Set;

@Component
@RequiredArgsConstructor
public class DatabaseReceivingAgencyProvider implements ReceivingAgencyProvider {
    private final EntityManager db;

    public record Linked(Agency agency, String ghiChu) {
    }

    @Override
    public String name() {
        return "database";
    }

    /**
     * Cơ quan trung ương luôn được trả về; cơ quan gắn địa phương chỉ khi nằm trong
     * phạm vi chọn.
     */
    /**
     * Cơ quan trung ương luôn được trả về; cơ quan gắn địa phương chỉ khi nằm trong
     * phạm vi chọn.
     * Không loại cơ quan chưa có địa chỉ: tên cơ quan vẫn cho người dùng biết nơi
     * nộp.
     */
    @Override
    public List<ProcedureDetail.Agency> find(int procedureId, Set<Integer> localityIds) {
        return linked(procedureId).stream()
                .filter(l -> isCentral(l.agency())
                        || (l.agency().getDiaPhuongId() != null
                                && localityIds.contains(l.agency().getDiaPhuongId())))
                .map(l -> toDto(l.agency(), l.ghiChu()))
                .toList();
    }

    /** Mọi cơ quan (hoặc loại cơ quan) được liên kết với thủ tục. */
    public List<Linked> linked(int procedureId) {
        return db.createQuery("""
                select a, link.ghiChu from ProcedureAgency link join Agency a on a.id = link.coQuanId
                where link.thuTucId = :procedure
                order by a.daKiemChung desc, a.ten, a.id
                """, Object[].class).setParameter("procedure", procedureId)
                .getResultList().stream()
                .map(pair -> new Linked((Agency) pair[0], (String) pair[1]))
                .toList();
    }

    public ProcedureDetail.Agency toDto(Agency a, String ghiChu) {
        String diaChi = (a.getDiaChi() == null || a.getDiaChi().isBlank()) ? null : a.getDiaChi();
        return new ProcedureDetail.Agency(a.getId(), a.getMa(), a.getTen(), a.getCap(),
                a.getDiaPhuongId(), diaChi, a.getViDo(), a.getKinhDo(), a.getSoDienThoai(),
                a.getEmail(), a.getWebsite(), a.getGioLamViec(), a.getGioPhatSo(), a.getNguonDiaChi(),
                a.getDaKiemChung(), a.getKiemChungLuc(), ghiChu);
    }

    static boolean hasAddress(Agency a) {
        return a.getDiaChi() != null && !a.getDiaChi().isBlank();
    }

    static boolean isCentral(Agency a) {
        return a.getDiaPhuongId() == null && "trung_uong".equalsIgnoreCase(String.valueOf(a.getCap()));
    }
}