package com.dvcguide.server.account.service;

import com.dvcguide.server.account.entity.UserAccount;
import com.dvcguide.server.account.repository.UserAccountRepository;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Locale;

@Service
public class GoogleLoginService {
    private final UserAccountRepository users;
    private final SessionService sessions;
    private final GoogleIdTokenVerifier google;

    public GoogleLoginService(UserAccountRepository users, SessionService sessions,
                              GoogleIdTokenVerifier google) {
        this.users = users;
        this.sessions = sessions;
        this.google = google;
    }

    public record GoogleCredentials(@NotBlank @Size(max = 4096) String idToken,
                                    @Size(max = 255) String device) {}

    @Transactional
    public AccountService.AuthResult login(GoogleCredentials request) {
        GoogleIdTokenVerifier.GoogleIdentity identity = google.verify(request.idToken());
        String email = identity.email().toLowerCase(Locale.ROOT);

        UserAccount user = users.findByEmailIgnoreCase(email).orElse(null);
        if (user == null) {
            user = new UserAccount();
            user.setEmail(email);
            user.setTenHienThi(displayName(identity.name(), email));
            users.saveAndFlush(user);          // không mật khẩu: mat_khau_hash = NULL
        } else if (user.getMatKhauHash() != null) {
            // Email đã có tài khoản mật khẩu: nối vào và xóa mật khẩu, vì server không xác minh
            // email lúc đăng ký thường. Nếu bỏ dòng này, người từng đăng ký trước bằng email của bạn
            // vẫn đăng nhập được vào tài khoản đó.
            user.setMatKhauHash(null);
        }
        return new AccountService.AuthResult(AccountService.Profile.from(user),
                sessions.issue(user.getId(), request.device()));
    }

    private static String displayName(String name, String email) {
        String value = (name == null || name.isBlank()) ? email.substring(0, email.indexOf('@')) : name.trim();
        return value.length() > 255 ? value.substring(0, 255) : value;
    }
}