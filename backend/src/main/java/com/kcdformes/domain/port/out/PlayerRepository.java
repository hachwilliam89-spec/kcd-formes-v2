package com.kcdformes.domain.port.out;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Profil public et progression des joueurs. Les identifiants de connexion passent par AccountRepository. */
public interface PlayerRepository {

    /**
     * bestWave = meilleure vague atteinte, toutes cartes confondues : base des déblocages et du classement.
     * guest = joue sans compte : mêmes déblocages, mais jamais classé.
     */
    record PlayerData(UUID id, String username, int elo, int bestWave, boolean guest) {}

    Optional<PlayerData> findById(UUID id);

    void updateBestWave(UUID playerId, int bestWave);

    /** Meilleurs joueurs hors invités, départagés par nom pour un ordre stable d'un appel à l'autre. */
    List<PlayerData> findTopByBestWave(int limit);

    /** Nombre de comptes strictement meilleurs, hors invités. */
    long countWithBestWaveAbove(int bestWave);
}
