package com.dvcguide.server.account.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;

@Slf4j
@Component
public class PasswordResetMailer {
    private final ObjectProvider<JavaMailSender> sender;
    private final String from;
    private final boolean logCode;

    public PasswordResetMailer(ObjectProvider<JavaMailSender> sender,
                               @Value("${app.mail.from:}") String from,
                               @Value("${app.password-reset.log-code:false}") boolean logCode) {
        this.sender = sender;
        this.from = from;
        this.logCode = logCode;
    }

    public void sendCode(String to, String code, int minutes) {
        JavaMailSender mail = sender.getIfAvailable();
        if (mail == null) {
            // Chưa cấu hình SMTP: chỉ in mã ra log khi bật cờ (dev). Production thì không bao giờ in.
            if (logCode) {
                log.warn("[DEV] Chưa cấu hình SMTP. Mã đặt lại mật khẩu của {} là {}", to, code);
            } else {
                log.error("Chưa cấu hình SMTP (spring.mail.host), không gửi được mã đặt lại mật khẩu.");
            }
            return;
        }
        SimpleMailMessage message = new SimpleMailMessage();
        if (!from.isBlank()) {
            message.setFrom(from);
        }
        message.setTo(to);
        message.setSubject("DVC Guide - Mã đặt lại mật khẩu");
        message.setText("Mã xác nhận đặt lại mật khẩu của bạn là: " + code + "\n\n"
                + "Mã có hiệu lực trong " + minutes + " phút. "
                + "Nếu bạn không yêu cầu, hãy bỏ qua email này.");
        try {
            mail.send(message);
        } catch (Exception ex) {
            log.error("Gửi email đặt lại mật khẩu thất bại", ex);
        }
    }
}
