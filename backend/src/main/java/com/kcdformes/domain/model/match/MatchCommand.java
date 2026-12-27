package com.kcdformes.domain.model.match;

import java.util.UUID;

/**
 * Intention d'un joueur pendant une partie. Mise en file à sa réception, puis
 * validée et appliquée au début du tick suivant (voir docs/MULTIPLAYER.md, § 5).
 * Les types restent des textes bruts : leur valeur est validée à l'application.
 */
public sealed interface MatchCommand {

    UUID playerId();

    record PlaceTower(UUID playerId, String towerType, int x, int y) implements MatchCommand {
        public PlaceTower {
            requireType(towerType);
        }
    }

    record SendCreep(UUID playerId, String enemyType) implements MatchCommand {
        public SendCreep {
            requireType(enemyType);
        }
    }

    record ChooseBonus(UUID playerId, String bonusType) implements MatchCommand {
        public ChooseBonus {
            requireType(bonusType);
        }
    }

    private static void requireType(String type) {
        if (type == null) throw new IllegalArgumentException("Type manquant");
    }
}
