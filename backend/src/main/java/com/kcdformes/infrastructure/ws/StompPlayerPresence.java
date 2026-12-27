package com.kcdformes.infrastructure.ws;

import com.kcdformes.domain.port.out.PlayerPresence;
import org.springframework.messaging.simp.user.SimpUserRegistry;
import org.springframework.stereotype.Component;

import java.util.UUID;

/**
 * Présence lue dans le registre des sessions STOMP de Spring, où un joueur est
 * connu par son playerId (voir StompAuthChannelInterceptor). Un joueur qui a deux
 * onglets reste connecté tant qu'il en garde un.
 */
@Component
public class StompPlayerPresence implements PlayerPresence {

    private final SimpUserRegistry userRegistry;

    public StompPlayerPresence(SimpUserRegistry userRegistry) {
        this.userRegistry = userRegistry;
    }

    @Override
    public boolean isConnected(UUID playerId) {
        return userRegistry.getUser(playerId.toString()) != null;
    }
}
