package com.kcdformes.testing;

import com.kcdformes.domain.port.out.MapScoreRepository;
import com.kcdformes.domain.port.out.PlayerRepository;

import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/** Joueurs et scores par carte en mémoire : doublure des ports PlayerRepository et MapScoreRepository. */
public class InMemoryPlayers implements PlayerRepository {

    private record ScoreKey(UUID playerId, String mapId) {}

    private final Map<UUID, PlayerData> players = new HashMap<>();
    private final Map<ScoreKey, Integer> scores = new HashMap<>();

    public UUID add(String username, int bestWave) {
        UUID id = UUID.randomUUID();
        players.put(id, new PlayerData(id, username, 1000, bestWave));
        return id;
    }

    @Override
    public Optional<PlayerData> findById(UUID id) {
        return Optional.ofNullable(players.get(id));
    }

    @Override
    public void updateBestWave(UUID playerId, int bestWave) {
        players.computeIfPresent(playerId,
                (id, player) -> new PlayerData(id, player.username(), player.elo(), bestWave));
    }

    @Override
    public List<PlayerData> findTopByBestWave(int limit) {
        return players.values().stream()
                .sorted(Comparator.comparingInt(PlayerData::bestWave).reversed().thenComparing(PlayerData::username))
                .limit(limit)
                .toList();
    }

    @Override
    public long countWithBestWaveAbove(int bestWave) {
        return players.values().stream().filter(player -> player.bestWave() > bestWave).count();
    }

    /** Vue « scores par carte » des mêmes joueurs. */
    public MapScoreRepository mapScores() {
        return new MapScores();
    }

    private class MapScores implements MapScoreRepository {

        @Override
        public Optional<MapScore> find(UUID playerId, String mapId) {
            return Optional.ofNullable(scores.get(new ScoreKey(playerId, mapId)))
                    .map(bestWave -> new MapScore(playerId, players.get(playerId).username(), bestWave));
        }

        @Override
        public void save(UUID playerId, String mapId, int bestWave) {
            scores.put(new ScoreKey(playerId, mapId), bestWave);
        }

        @Override
        public List<MapScore> findTop(String mapId, int limit) {
            return scores.keySet().stream()
                    .filter(key -> key.mapId().equals(mapId))
                    .flatMap(key -> find(key.playerId(), mapId).stream())
                    .sorted(Comparator.comparingInt(MapScore::bestWave).reversed().thenComparing(MapScore::username))
                    .limit(limit)
                    .toList();
        }

        @Override
        public long countWithBestWaveAbove(String mapId, int bestWave) {
            return findTop(mapId, Integer.MAX_VALUE).stream().filter(score -> score.bestWave() > bestWave).count();
        }
    }
}
