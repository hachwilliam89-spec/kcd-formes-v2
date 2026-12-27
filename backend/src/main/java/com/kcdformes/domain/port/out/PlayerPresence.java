package com.kcdformes.domain.port.out;

import java.util.UUID;

/** Port de présence : dit si un joueur a une connexion temps réel ouverte. */
public interface PlayerPresence {
    boolean isConnected(UUID playerId);
}
