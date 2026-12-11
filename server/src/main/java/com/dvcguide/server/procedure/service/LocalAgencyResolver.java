package com.dvcguide.server.procedure.service;

import com.dvcguide.server.catalog.entity.Agency;
import com.dvcguide.server.catalog.entity.Locality;
import com.dvcguide.server.procedure.dto.ProcedureDetail;
import jakarta.persistence.EntityManager;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

import java.util.ArrayList;
import java.util.List;

/**
 * Biến "loại cơ quan" (dia_phuong_id = NULL, cấp xã/tỉnh) thành cơ quan cụ thể
 * cho địa phương
 * đang chọn. Tên sinh theo quy tắc, KHÔNG dùng AI. Khóa chống trùng: co_quan.ma
 * = auto:<loại>:<địa phương>.
 */
@Component
@RequiredArgsConstructor
public class LocalAgencyResolver {
    private final EntityManager db;
    private final DatabaseReceivingAgencyProvider database;
    private final GroqAddressService groq;

    public record Outcome(List<ProcedureDetail.Agency> agencies, boolean needsCommune) {
    }

    public Outcome resolve(int procedureId, Locality selected) {
        boolean communeSelected = selected.getParentId() != null;
        Locality province = communeSelected ? db.find(Locality.class, selected.getParentId()) : selected;
        var result = new ArrayList<ProcedureDetail.Agency>();
        boolean needsCommune = false;

        for (var link : database.linked(procedureId)) {
            Agency template = link.agency();
            if (template.getDiaPhuongId() != null)
                continue; // cơ quan đã gắn địa phương: provider lo
            String cap = String.valueOf(template.getCap());
            Locality target;
            if ("xa".equalsIgnoreCase(cap)) {
                if (!communeSelected) {
                    needsCommune = true;
                    continue;
                }
                target = selected;
            } else if ("tinh".equalsIgnoreCase(cap)) {
                target = province;
            } else {
                continue; // trung_uong (provider lo) và huyen (đã bỏ)
            }
            if (target == null)
                continue;
            result.add(database.toDto(findOrCreate(template, target, province), link.ghiChu()));
        }
        return new Outcome(result, needsCommune);
    }

    private Agency findOrCreate(Agency template, Locality target, Locality province) {
        String ma = "auto:" + template.getId() + ":" + target.getId();
        Agency found = byMa(ma);
        if (found == null) {
            db.createNativeQuery("""
                    insert into co_quan (ma, ten, cap, dia_phuong_id, nguon_dia_chi, da_kiem_chung)
                    values (:ma, :ten, :cap, :dp, 'du_lieu_goc', 0)
                    on duplicate key update id = id
                    """)
                    .setParameter("ma", ma)
                    .setParameter("ten", buildName(template.getTen(), target.getTen()))
                    .setParameter("cap", String.valueOf(template.getCap()).toLowerCase())
                    .setParameter("dp", target.getId())
                    .executeUpdate();
            found = byMa(ma);
        }
        // Chưa có địa chỉ: nhờ AI điền ở nền (không làm chậm lần tra này; mặc định
        // tắt).
        if (found != null && (found.getDiaChi() == null || found.getDiaChi().isBlank())) {
            groq.requestFill(found.getId(), found.getTen(), province != null ? province.getTen() : "");
        }
        return found;
    }

    private Agency byMa(String ma) {
        return db.createQuery("select a from Agency a where a.ma = :ma", Agency.class)
                .setParameter("ma", ma).getResultStream().findFirst().orElse(null);
    }

    /** "Công an cấp Xã" + "Phường Hải Châu" -> "Công an phường Hải Châu". */
    static String buildName(String templateName, String localityName) {
        String base = templateName
                .replaceAll("(?iu)\\s+cấp\\s+(xã|tỉnh|huyện)(?=\\s|$)", "")
                .replaceAll("(?iu)\\s+tỉnh và thành phố trực thuộc trung ương(?=\\s|$)", "")
                .trim();
        String place = localityName.isEmpty() ? localityName
                : Character.toLowerCase(localityName.charAt(0)) + localityName.substring(1);
        return base + " " + place;
    }
}