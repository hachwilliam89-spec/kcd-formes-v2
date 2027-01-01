package com.kcdformes.domain.port.out;

import java.time.Duration;
import java.util.UUID;

/** Délivre le jeton d'accès d'un joueur authentifié. */
public interface AccessTokenIssuer {
    String generateToken(UUID playerId, String username);

    /** Jeton d'un invité : il ouvre le solo, pas le temps réel. */
    String generateGuestToken(UUID playerId, String username);

    Duration tokenLifetime();
}
