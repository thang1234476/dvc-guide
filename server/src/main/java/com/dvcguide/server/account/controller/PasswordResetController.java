package com.dvcguide.server.account.controller;

import com.dvcguide.server.account.service.PasswordResetService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/auth")
@RequiredArgsConstructor
public class PasswordResetController {
    private final PasswordResetService resets;

    public record ForgotRequest(@NotBlank @Email @Size(max = 255) String email) {}

    public record ResetRequest(@NotBlank @Email @Size(max = 255) String email,
                               @NotBlank @Pattern(regexp = "\\d{6}", message = "Mã gồm 6 chữ số.") String code,
                               @NotBlank @Size(min = 8, max = 72) String newPassword) {}

    @PostMapping("/forgot-password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void forgot(@Valid @RequestBody ForgotRequest request) {
        resets.request(request.email());
    }

    @PostMapping("/reset-password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void reset(@Valid @RequestBody ResetRequest request) {
        resets.reset(request.email(), request.code(), request.newPassword());
    }
}
