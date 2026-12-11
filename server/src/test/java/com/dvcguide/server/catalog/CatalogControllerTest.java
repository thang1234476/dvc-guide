package com.dvcguide.server.catalog;

import com.dvcguide.server.catalog.entity.Locality;
import com.dvcguide.server.common.model.AdministrativeLevel;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.support.TransactionTemplate;

import java.nio.charset.StandardCharsets;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:catalog_test;DB_CLOSE_DELAY=-1;MODE=MySQL")
@AutoConfigureMockMvc
@ActiveProfiles("test")
class CatalogControllerTest {
    @Autowired MockMvc mvc;
    @Autowired EntityManager db;
    @Autowired TransactionTemplate tx;

    private int hanoiId;
    private int danangId;

    @BeforeEach
    void setUp() {
        int[] ids = tx.execute(status -> {
            db.createQuery("delete from Locality").executeUpdate();
            Locality hanoi = locality("01", "Thành phố Hà Nội", AdministrativeLevel.tinh, null);
            Locality danang = locality("48", "Thành phố Đà Nẵng", AdministrativeLevel.tinh, null);
            Locality daklak = locality("66", "Tỉnh Đắk Lắk", AdministrativeLevel.tinh, null);
            Locality angiang = locality("91", "Tỉnh An Giang", AdministrativeLevel.tinh, null);

            locality("00004", "Phường Ba Đình", AdministrativeLevel.xa, hanoi.getId());
            locality("20194", "Phường Hải Châu", AdministrativeLevel.xa, danang.getId());
            locality("20200", "Phường Điện Bàn", AdministrativeLevel.xa, danang.getId());
            locality("20332", "Xã Hòa Vang", AdministrativeLevel.xa, danang.getId());
            locality("20335", "Đặc khu Hoàng Sa", AdministrativeLevel.xa, danang.getId());
            return new int[]{hanoi.getId(), danang.getId(), daklak.getId(), angiang.getId()};
        });
        hanoiId = ids[0];
        danangId = ids[1];
    }

    @Test
    void defaultReturnsTopLevelProvincesSortedInVietnamese() throws Exception {
        mvc.perform(get("/api/v1/catalog/localities"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.success").value(true))
                .andExpect(jsonPath("$.data.length()").value(4))
                // Thành phố Đà Nẵng < Thành phố Hà Nội < Tỉnh An Giang < Tỉnh Đắk Lắk
                .andExpect(jsonPath("$.data[0].name").value("Thành phố Đà Nẵng"))
                .andExpect(jsonPath("$.data[1].name").value("Thành phố Hà Nội"))
                .andExpect(jsonPath("$.data[2].name").value("Tỉnh An Giang"))
                .andExpect(jsonPath("$.data[3].name").value("Tỉnh Đắk Lắk"));
    }

    @Test
    void parentIdReturnsCommunesOfProvinceSortedInVietnamese() throws Exception {
        mvc.perform(get("/api/v1/catalog/localities").param("parentId", String.valueOf(danangId)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(4))
                // Đặc khu Hoàng Sa < Phường Điện Bàn < Phường Hải Châu < Xã Hòa Vang
                .andExpect(jsonPath("$.data[0].name").value("Đặc khu Hoàng Sa"))
                .andExpect(jsonPath("$.data[1].name").value("Phường Điện Bàn"))
                .andExpect(jsonPath("$.data[2].name").value("Phường Hải Châu"))
                .andExpect(jsonPath("$.data[3].name").value("Xã Hòa Vang"));
    }

    @Test
    void supportsLevelAndAccentInsensitiveSearchIncludingDd() throws Exception {
        String body = mvc.perform(get("/api/v1/catalog/localities").param("q", "da nang"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].code").value("48"))
                .andExpect(jsonPath("$.data[0].name").value("Thành phố Đà Nẵng"))
                .andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8);
        org.assertj.core.api.Assertions.assertThat(body).contains("Thành phố Đà Nẵng");

        mvc.perform(get("/api/v1/catalog/localities").param("q", "dak lak"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].code").value("66"));

        mvc.perform(get("/api/v1/catalog/localities").param("level", "xa").param("q", "dien ban"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].name").value("Phường Điện Bàn"));

        mvc.perform(get("/api/v1/catalog/localities").param("level", "tinh"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(4));

        mvc.perform(get("/api/v1/catalog/localities")
                        .param("parentId", String.valueOf(hanoiId))
                        .param("level", "xa"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.length()").value(1))
                .andExpect(jsonPath("$.data[0].name").value("Phường Ba Đình"));
    }

    private Locality locality(String code, String name, AdministrativeLevel level, Integer parentId) {
        Locality row = new Locality();
        row.setMa(code);
        row.setTen(name);
        row.setCap(level);
        row.setParentId(parentId);
        db.persist(row);
        return row;
    }
}
