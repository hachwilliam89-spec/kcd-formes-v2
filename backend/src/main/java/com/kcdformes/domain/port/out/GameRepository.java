package com.kcdformes.domain.port.out;

import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.Game.ModePartie;
import com.kcdformes.domain.model.GameMap;

import java.util.Optional;
import java.util.UUID;

/** Stockage des parties solo. La carte se charge à part : la plupart des lectures n'en ont pas besoin. */
public interface GameRepository {

    /** Partie à créer ; l'identifiant est attribué par le stockage. */
    record NewGame(UUID playerId, String castleName, String mapId, long seed, int gold, GameMap map, ModePartie mode) {}

    Game create(NewGame newGame);

    Optional<Game> derniereMission(UUID joueur);

    Optional<Game> findById(UUID gameId);

    /** Enregistre la progression et le château, sans toucher à la carte (voir saveMap). */
    void save(Game game);

    Optional<GameMap> findMapByGameId(UUID gameId);

    void saveMap(UUID gameId, GameMap map);
}
