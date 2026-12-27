package com.kcdformes.domain.port.out;

import java.util.UUID;

/** Délivre le jeton d'accès d'un joueur authentifié. */
public interface AccessTokenIssuer {
    String generateToken(UUID playerId, String username);
}
