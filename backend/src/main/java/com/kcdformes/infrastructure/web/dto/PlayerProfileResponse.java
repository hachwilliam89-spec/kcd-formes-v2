package com.kcdformes.infrastructure.web.dto;

import com.kcdformes.domain.port.out.PlayerRepository.PlayerData;

import java.util.UUID;

/**
 * Profil de compte exposé au frontend : progression méta (bestWave) utilisée
 * pour déterminer les déblocages (tours, etc.), distincte de l'or par partie.
 */
public record PlayerProfileResponse(
        UUID playerId,
        String username,
        int elo,
        int bestWave,
        boolean guest
) {
    public static PlayerProfileResponse from(PlayerData player) {
        return new PlayerProfileResponse(player.id(), player.username(), player.elo(), player.bestWave(),
                player.guest());
    }
}
