package com.kcdformes.testing;

import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.GameStatus;
import com.kcdformes.domain.port.out.GameRepository;

import java.util.HashMap;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/** Doublure en mémoire du port GameRepository, partagée par les tests du domaine et des use cases. */
public class InMemoryGameRepository implements GameRepository {

    private final Map<UUID, Game> games = new HashMap<>();
    private final Map<UUID, GameMap> maps = new HashMap<>();

    @Override
    public Game create(NewGame newGame) {
        Game game = new Game(UUID.randomUUID(), newGame.playerId(),
                new Castle(newGame.playerId(), newGame.castleName()), newGame.mapId(), newGame.seed(),
                new Game.Progress(GameStatus.IN_PROGRESS, 0, newGame.gold(), 0, false, null));
        save(game);
        saveMap(game.getId(), newGame.map());
        return game;
    }

    @Override
    public Optional<Game> findById(UUID gameId) {
        return Optional.ofNullable(games.get(gameId));
    }

    @Override
    public void save(Game game) {
        games.put(game.getId(), game);
    }

    @Override
    public Optional<GameMap> findMapByGameId(UUID gameId) {
        return Optional.ofNullable(maps.get(gameId));
    }

    @Override
    public void saveMap(UUID gameId, GameMap map) {
        maps.put(gameId, map);
    }

    @Override
    public void deleteAllOf(UUID playerId) {
        games.values().removeIf(game -> game.belongsTo(playerId));
        maps.keySet().retainAll(games.keySet());
    }
}
