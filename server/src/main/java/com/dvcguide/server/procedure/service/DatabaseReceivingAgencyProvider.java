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

    @Override public String name() { return "database"; }

    @Override
    public List<ProcedureDetail.Agency> find(int procedureId, Set<Integer> localityIds) {
        return db.createQuery("""
                select a, link.ghiChu from ProcedureAgency link join Agency a on a.id = link.coQuanId
                where link.thuTucId = :procedure and a.diaPhuongId in :localities
                and a.diaChi is not null and length(trim(a.diaChi)) > 0
                order by a.daKiemChung desc, a.ten, a.id
                """, Object[].class).setParameter("procedure", procedureId).setParameter("localities", localityIds)
                .getResultList().stream().map(pair -> {
                    Agency a = (Agency) pair[0];
                    return new ProcedureDetail.Agency(a.getId(), a.getMa(), a.getTen(), a.getCap(),
                            a.getDiaPhuongId(), a.getDiaChi(), a.getViDo(), a.getKinhDo(), a.getSoDienThoai(),
                            a.getEmail(), a.getWebsite(), a.getGioLamViec(), a.getGioPhatSo(), a.getNguonDiaChi(),
                            a.getDaKiemChung(), a.getKiemChungLuc(), (String) pair[1]);
                }).toList();
    }
}
