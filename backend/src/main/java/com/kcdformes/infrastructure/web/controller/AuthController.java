package com.kcdformes.infrastructure.web.controller;

import com.kcdformes.application.usecase.AuthService;
import com.kcdformes.infrastructure.web.dto.AuthResponse;
import com.kcdformes.infrastructure.web.dto.LoginRequest;
import com.kcdformes.infrastructure.web.dto.RegisterRequest;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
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
}
