package com.kcdformes.infrastructure.config;

import com.kcdformes.domain.port.out.AccessTokenIssuer;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import javax.crypto.SecretKey;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Date;
import java.util.UUID;

/**
 * Factory pattern — centralise la création et validation des JWT.
 * Aucune logique métier ici, uniquement la mécanique des tokens.
 */
@Component
public class JwtTokenFactory implements AccessTokenIssuer {

    private static final String GUEST_CLAIM = "guest";

    private final SecretKey secretKey;
    private final long expirationMs;

    public JwtTokenFactory(
            @Value("${jwt.secret}") String secret,
            @Value("${jwt.expiration-ms}") long expirationMs) {
        this.secretKey = Keys.hmacShaKeyFor(secret.getBytes(StandardCharsets.UTF_8));
        this.expirationMs = expirationMs;
    }

    @Override
    public String generateToken(UUID playerId, String username) {
        return buildToken(playerId, username, false);
    }

    @Override
    public String generateGuestToken(UUID playerId, String username) {
        return buildToken(playerId, username, true);
    }

    @Override
    public Duration tokenLifetime() {
        return Duration.ofMillis(expirationMs);
    }

    private String buildToken(UUID playerId, String username, boolean guest) {
        return Jwts.builder()
                .subject(playerId.toString())
                .claim("username", username)
                .claim(GUEST_CLAIM, guest)
                .issuedAt(new Date())
                .expiration(new Date(System.currentTimeMillis() + expirationMs))
                .signWith(secretKey)
                .compact();
    }

    public Claims parseToken(String token) {
        return Jwts.parser()
                .verifyWith(secretKey)
                .build()
                .parseSignedClaims(token)
                .getPayload();
    }

    public boolean isTokenValid(String token) {
        try {
            parseToken(token);
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public UUID extractPlayerId(String token) {
        return UUID.fromString(parseToken(token).getSubject());
    }

    /** Un jeton émis avant l'arrivée des invités n'a pas cette information : c'est un compte. */
    public boolean isGuest(String token) {
        return Boolean.TRUE.equals(parseToken(token).get(GUEST_CLAIM, Boolean.class));
    }

    public String extractUsername(String token) {
        return parseToken(token).get("username", String.class);
    }
}
