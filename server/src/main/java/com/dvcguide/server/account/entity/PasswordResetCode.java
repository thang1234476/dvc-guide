package com.dvcguide.server.account.entity;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import lombok.Getter;
import lombok.Setter;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.annotations.UuidGenerator;
import org.hibernate.type.SqlTypes;

import java.time.LocalDateTime;

@Entity
@Table(name = "ma_dat_lai_mat_khau")
@Getter
@Setter
public class PasswordResetCode {

    @Id
    @UuidGenerator
    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "id", nullable = false, length = 36)
    private String id;

    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "nguoi_dung_id", nullable = false, length = 36)
    private String nguoiDungId;

    @JdbcTypeCode(SqlTypes.CHAR)
    @Column(name = "ma_hash", nullable = false, length = 64)
    private String maHash;

    @Column(name = "tao_luc", nullable = false)
    private LocalDateTime taoLuc;

    @Column(name = "het_han_luc", nullable = false)
    private LocalDateTime hetHanLuc;

    @Column(name = "so_lan_sai", nullable = false)
    private Integer soLanSai = 0;

    @Column(name = "da_dung_luc")
    private LocalDateTime daDungLuc;
}
