package com.kcdformes.domain.port.out;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Meilleure vague de chaque joueur sur chaque carte (classement par carte). */
public interface MapScoreRepository {

    record MapScore(UUID playerId, String username, int bestWave) {}

    Optional<MapScore> find(UUID playerId, String mapId);

    /** Crée ou remplace le score du joueur sur cette carte. */
    void save(UUID playerId, String mapId, int bestWave);

    /** Meilleurs joueurs de la carte, départagés par nom. */
    List<MapScore> findTop(String mapId, int limit);

    long countWithBestWaveAbove(String mapId, int bestWave);
}
