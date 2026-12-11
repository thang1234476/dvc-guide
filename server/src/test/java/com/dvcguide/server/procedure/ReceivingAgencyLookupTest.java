package com.dvcguide.server.procedure;

import com.dvcguide.server.catalog.entity.Agency;
import com.dvcguide.server.catalog.entity.Locality;
import com.dvcguide.server.common.model.AdministrativeLevel;
import com.dvcguide.server.common.model.ProcedureStatus;
import com.dvcguide.server.procedure.entity.Procedure;
import com.dvcguide.server.procedure.entity.ProcedureAgency;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.support.TransactionTemplate;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import static org.hamcrest.Matchers.everyItem;
import static org.hamcrest.Matchers.matchesPattern;
import static org.hamcrest.Matchers.not;

@SpringBootTest(properties = {"spring.datasource.url=jdbc:h2:mem:receiving;DB_CLOSE_DELAY=-1;MODE=MySQL",
        "integration.agency-lookup.provider=database"})
@AutoConfigureMockMvc
@ActiveProfiles("test")
class ReceivingAgencyLookupTest {
    @Autowired MockMvc mvc;
    @Autowired EntityManager db;
    @Autowired TransactionTemplate tx;

    @Test
    void returnsAgenciesLinkedToProcedureInSelectedAreaItsChildrenAndParentsEvenWithoutAddress() throws Exception {
        int[] ids = tx.execute(s -> {
            var p = procedure(ProcedureStatus.dang_dung);
            var other = procedure(ProcedureStatus.dang_dung);
            var province = locality(null); var ward = locality(province.getId()); var outside = locality(null);
            agency(p, ward, "Cơ quan đã xác minh", "Số 1, đường kiểm thử, phường kiểm thử", true);
            agency(p, province, "Cơ quan theo nguồn", "Số 2, đường kiểm thử, tỉnh kiểm thử", false);
            agency(p, ward, "Thiếu địa chỉ", "   ", true);
            agency(p, outside, "Sai địa phương", "Số 3, ngoài khu vực", true);
            agency(other, ward, "Không liên kết thủ tục", "Số 4, đường kiểm thử", true);
            return new int[]{p.getId(), province.getId(), ward.getId()};
        });
        // Chọn tỉnh: lấy cơ quan của tỉnh + phường con, kể cả cơ quan chưa có địa chỉ; loại cơ quan ngoài khu vực.
        mvc.perform(get(path(ids[0])).param("localityId", ""+ids[1])).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("found"))
                .andExpect(jsonPath("$.data.source").value("database"))
                .andExpect(jsonPath("$.data.agencies.length()").value(3))
                .andExpect(jsonPath("$.data.agencies[0].verified").value(true))
                .andExpect(jsonPath("$.data.agencies[0].address").value("Số 1, đường kiểm thử, phường kiểm thử"))
                .andExpect(jsonPath("$.data.agencies[*].address", everyItem(not(matchesPattern("\\s*")))));
        // Chọn phường: cơ quan của phường (đã xác minh + chưa có địa chỉ) và cơ quan của tỉnh cha; vẫn loại cơ quan ngoài khu vực.
        mvc.perform(get(path(ids[0])).param("localityId", ""+ids[2])).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.agencies.length()").value(3));
        // Existing API remains compatible and can still resolve selected agency IDs.
        mvc.perform(get("/api/v1/procedures/"+ids[0])).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.agencies.length()").value(4));
    }

    @Test
    void emptyResultDoesNotInventAddressAndInvalidScopeIsRejected() throws Exception {
        int[] ids = tx.execute(s -> new int[]{procedure(ProcedureStatus.dang_dung).getId(),
                locality(null).getId(), procedure(ProcedureStatus.nhap).getId()});
        mvc.perform(get(path(ids[0])).param("localityId", ""+ids[1])).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.status").value("no_data"))
                .andExpect(jsonPath("$.data.agencies").isEmpty());
        mvc.perform(get(path(ids[0])).param("localityId", "-1")).andExpect(status().isNotFound());
        mvc.perform(get(path(ids[2])).param("localityId", ""+ids[1])).andExpect(status().isNotFound());
        mvc.perform(get(path(ids[0]))).andExpect(status().isBadRequest());
    }

    @Test
    void malformedLocalityCycleCannotLoopForeverOrLeakAnotherArea() throws Exception {
        int[] ids = tx.execute(s -> {
            var p = procedure(ProcedureStatus.dang_dung);
            var a = locality(null); var b = locality(a.getId()); a.setParentId(b.getId());
            agency(p, b, "Cơ quan trong vùng", "Số 5, địa chỉ kiểm thử", false);
            return new int[]{p.getId(), a.getId()};
        });
        mvc.perform(get(path(ids[0])).param("localityId", ""+ids[1])).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.agencies.length()").value(1));
    }

    private String path(int id) { return "/api/v1/procedures/"+id+"/receiving-agencies"; }
    private Procedure procedure(ProcedureStatus status) {
        var p = new Procedure(); p.setTen("Thủ tục tra cứu địa chỉ");
        p.setMaThuTuc("LOOKUP-"+java.util.UUID.randomUUID()); p.setTrangThai(status); db.persist(p); return p;
    }
    private Locality locality(Integer parent) {
        var l = new Locality(); l.setTen("Địa phương kiểm thử"); l.setCap(AdministrativeLevel.tinh);
        l.setParentId(parent); db.persist(l); return l;
    }
    private void agency(Procedure p, Locality l, String name, String address, boolean verified) {
        var a = new Agency(); a.setTen(name); a.setDiaChi(address); a.setCap(AdministrativeLevel.xa);
        a.setDiaPhuongId(l.getId()); a.setDaKiemChung(verified); db.persist(a);
        var link = new ProcedureAgency(); link.setThuTucId(p.getId()); link.setCoQuanId(a.getId()); db.persist(link);
    }
}