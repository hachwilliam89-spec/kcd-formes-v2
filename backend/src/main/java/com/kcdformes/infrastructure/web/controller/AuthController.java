package com.kcdformes.infrastructure.web.controller;

import com.kcdformes.application.usecase.AuthService;
import com.kcdformes.application.usecase.GuestService;
import com.kcdformes.infrastructure.web.dto.AuthResponse;
import com.kcdformes.infrastructure.web.dto.LoginRequest;
import com.kcdformes.infrastructure.web.dto.RegisterRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;
    private final GuestService guestService;

    public AuthController(AuthService authService, GuestService guestService) {
        this.authService = authService;
        this.guestService = guestService;
    }

    @PostMapping("/register")
    public ResponseEntity<AuthResponse> register(@Valid @RequestBody RegisterRequest request) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(AuthResponse.from(authService.register(request.username(), request.email(), request.password())));
    }

    @PostMapping("/login")
    public ResponseEntity<AuthResponse> login(@Valid @RequestBody LoginRequest request) {
        return ResponseEntity.ok(AuthResponse.from(authService.login(request.username(), request.password())));
    }

    /** « Essayer sans compte » : ouvre une session d'invité, sans rien demander au visiteur. */
    @PostMapping("/guest")
    public ResponseEntity<AuthResponse> playAsGuest() {
        return ResponseEntity.status(HttpStatus.CREATED).body(AuthResponse.from(guestService.openSession()));
    }

    /** L'invité connecté crée un compte et garde sa progression ; le nouveau jeton remplace l'ancien. */
    @PostMapping("/guest/account")
    public ResponseEntity<AuthResponse> createAccountFromGuest(@Valid @RequestBody RegisterRequest request,
                                                               Authentication auth) {
        return ResponseEntity.ok(AuthResponse.from(guestService.createAccount(
                UUID.fromString(auth.getName()), request.username(), request.email(), request.password())));
    }
}
