package com.dvcguide.server.account.service;

import com.dvcguide.server.account.entity.PasswordResetCode;
import com.dvcguide.server.account.entity.UserAccount;
import com.dvcguide.server.account.repository.PasswordResetCodeRepository;
import com.dvcguide.server.account.repository.UserAccountRepository;
import jakarta.persistence.EntityManager;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.time.ZoneOffset;
import java.util.HexFormat;

@Service
@RequiredArgsConstructor
public class PasswordResetService {
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final int CODE_MINUTES = 15;
    private static final int RESEND_COOLDOWN_SECONDS = 60;
    private static final int MAX_WRONG_ATTEMPTS = 5;
    private static final String INVALID = "Mã không đúng hoặc đã hết hạn.";

    private final UserAccountRepository users;
    private final PasswordResetCodeRepository codes;
    private final PasswordEncoder passwords;
    private final PasswordResetMailer mailer;
    private final EntityManager db;

    /** Luôn trả về bình thường dù email có tồn tại hay không (tránh dò email). */
    @Transactional
    public void request(String email) {
        UserAccount user = users.findByEmailIgnoreCase(email).orElse(null);
        if (user == null) {
            return;
        }
        LocalDateTime now = now();
        var latest = codes.findFirstByNguoiDungIdAndDaDungLucIsNullOrderByTaoLucDesc(user.getId());
        if (latest.isPresent() && latest.get().getTaoLuc().plusSeconds(RESEND_COOLDOWN_SECONDS).isAfter(now)) {
            return; // vừa gửi xong, chưa cho gửi lại
        }
        latest.ifPresent(old -> old.setDaDungLuc(now)); // vô hiệu hóa mã cũ

        String code = String.format("%06d", RANDOM.nextInt(1_000_000));
        PasswordResetCode entry = new PasswordResetCode();
        entry.setNguoiDungId(user.getId());
        entry.setMaHash(hash(user.getId(), code));
        entry.setTaoLuc(now);
        entry.setHetHanLuc(now.plusMinutes(CODE_MINUTES));
        codes.save(entry);

        mailer.sendCode(user.getEmail(), code, CODE_MINUTES);
    }

    /** noRollbackFor: để số lần nhập sai vẫn được lưu khi ném lỗi 400. */
    @Transactional(noRollbackFor = ResponseStatusException.class)
    public void reset(String email, String code, String newPassword) {
        if (newPassword.getBytes(StandardCharsets.UTF_8).length > 72) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Mật khẩu tối đa 72 byte UTF-8.");
        }
        UserAccount user = users.findByEmailIgnoreCase(email)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, INVALID));
        LocalDateTime now = now();
        PasswordResetCode entry = codes
                .findFirstByNguoiDungIdAndDaDungLucIsNullOrderByTaoLucDesc(user.getId())
                .filter(c -> c.getHetHanLuc().isAfter(now))
                .filter(c -> c.getSoLanSai() < MAX_WRONG_ATTEMPTS)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.BAD_REQUEST, INVALID));

        boolean ok = MessageDigest.isEqual(
                entry.getMaHash().getBytes(StandardCharsets.UTF_8),
                hash(user.getId(), code).getBytes(StandardCharsets.UTF_8));
        if (!ok) {
            entry.setSoLanSai(entry.getSoLanSai() + 1);
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, INVALID);
        }

        entry.setDaDungLuc(now);
        user.setMatKhauHash(passwords.encode(newPassword));
        // Đổi mật khẩu xong thì đăng xuất mọi thiết bị.
        db.createQuery("update LoginSession s set s.dangXuatLuc = :now "
                        + "where s.nguoiDungId = :user and s.dangXuatLuc is null")
                .setParameter("now", now)
                .setParameter("user", user.getId())
                .executeUpdate();
    }

    private static LocalDateTime now() {
        return LocalDateTime.now(ZoneOffset.UTC);
    }

    private static String hash(String userId, String code) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest((userId + ":" + code).getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException(ex);
        }
    }
}
