package com.dvcguide.server.account.repository;

import com.dvcguide.server.account.entity.PasswordResetCode;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface PasswordResetCodeRepository extends JpaRepository<PasswordResetCode, String> {
    Optional<PasswordResetCode> findFirstByNguoiDungIdAndDaDungLucIsNullOrderByTaoLucDesc(String nguoiDungId);
}
