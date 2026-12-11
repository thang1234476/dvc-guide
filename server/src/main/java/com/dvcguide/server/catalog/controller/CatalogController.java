package com.dvcguide.server.catalog.controller;

import com.dvcguide.server.catalog.entity.Locality;
import com.dvcguide.server.catalog.entity.ProcedureField;
import com.dvcguide.server.common.model.AdministrativeLevel;
import com.dvcguide.server.common.response.ApiResponse;
import com.dvcguide.server.common.util.VietnameseText;
import com.dvcguide.server.procedure.dto.ProcedureSummary.Field;
import jakarta.persistence.EntityManager;
import jakarta.persistence.TypedQuery;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.text.Collator;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;

@RestController
@RequestMapping("/api/v1/catalog")
@RequiredArgsConstructor
public class CatalogController {
    private static final Locale VI_LOCALE = Locale.forLanguageTag("vi-VN");
    private final EntityManager db;

    public record LocalityView(int id, String code, String name, AdministrativeLevel level, Integer parentId) {}

    @GetMapping("/fields")
    public ApiResponse<List<Field>> fields() {
        return ApiResponse.success(db.createQuery("select f from ProcedureField f order by f.ten, f.id", ProcedureField.class)
                .getResultList().stream().map(f -> new Field(f.getId(), f.getMa(), f.getTen())).toList());
    }

    @GetMapping("/localities")
    public ApiResponse<List<LocalityView>> localities(
            @RequestParam(required = false) Integer parentId,
            @RequestParam(required = false) AdministrativeLevel level,
            @RequestParam(required = false) @Size(max = 250) String q) {
        TypedQuery<Locality> query;
        if (parentId != null && level != null) {
            query = db.createQuery("select l from Locality l where l.parentId = :parent and l.cap = :level", Locality.class)
                    .setParameter("parent", parentId)
                    .setParameter("level", level);
        } else if (parentId != null) {
            query = db.createQuery("select l from Locality l where l.parentId = :parent", Locality.class)
                    .setParameter("parent", parentId);
        } else if (level != null) {
            query = db.createQuery("select l from Locality l where l.cap = :level", Locality.class)
                    .setParameter("level", level);
        } else {
            query = db.createQuery("select l from Locality l where l.parentId is null", Locality.class);
        }

        String keyword = (q == null || q.isBlank()) ? null
                : VietnameseText.forSearch(q).replaceAll("\\s+", " ");
        Collator viCollator = Collator.getInstance(VI_LOCALE);
        viCollator.setStrength(Collator.TERTIARY);

        List<LocalityView> items = query.getResultList().stream()
                .filter(l -> keyword == null || VietnameseText.forSearch(l.getTen()).contains(keyword))
                .sorted(Comparator.comparing(Locality::getTen, viCollator).thenComparing(Locality::getId))
                .map(l -> new LocalityView(l.getId(), l.getMa(), l.getTen(), l.getCap(), l.getParentId()))
                .toList();
        return ApiResponse.success(items);
    }
}
