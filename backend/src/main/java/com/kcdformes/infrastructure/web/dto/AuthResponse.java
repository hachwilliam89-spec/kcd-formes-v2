package com.kcdformes.infrastructure.web.dto;

import com.kcdformes.application.usecase.AuthService.Session;

import java.util.UUID;

public record AuthResponse(
        String token,
        UUID playerId,
        String username,
        boolean guest
) {
    public static AuthResponse from(Session session) {
        return new AuthResponse(session.token(), session.playerId(), session.username(), session.guest());
    }
}
