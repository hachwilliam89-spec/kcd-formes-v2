package com.kcdformes.infrastructure.persistence.repository;

import com.kcdformes.domain.port.out.MapScoreRepository;
import com.kcdformes.infrastructure.persistence.entity.PlayerMapScoreEntity;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Adapte le port MapScoreRepository à JPA (table player_map_score, une ligne par joueur et par carte). */
@Component
public class MapScoreRepositoryAdapter implements MapScoreRepository {

    private final PlayerMapScoreJpaRepository scoreJpaRepository;
    private final PlayerJpaRepository playerJpaRepository;

    public MapScoreRepositoryAdapter(PlayerMapScoreJpaRepository scoreJpaRepository,
                                     PlayerJpaRepository playerJpaRepository) {
        this.scoreJpaRepository = scoreJpaRepository;
        this.playerJpaRepository = playerJpaRepository;
    }

    @Override
    public Optional<MapScore> find(UUID playerId, String mapId) {
        return scoreJpaRepository.findByPlayer_IdAndMapId(playerId, mapId).map(MapScoreRepositoryAdapter::toScore);
    }

    @Override
    public void save(UUID playerId, String mapId, int bestWave) {
        PlayerMapScoreEntity score = scoreJpaRepository.findByPlayer_IdAndMapId(playerId, mapId)
                .orElseGet(() -> new PlayerMapScoreEntity(
                        UUID.randomUUID(), playerJpaRepository.getReferenceById(playerId), mapId, 0));
        score.setBestWave(bestWave);
        scoreJpaRepository.save(score);
    }

    @Override
    public List<MapScore> findTop(String mapId, int limit) {
        return scoreJpaRepository.findTopByMap(mapId, PageRequest.of(0, limit)).stream()
                .map(MapScoreRepositoryAdapter::toScore)
                .toList();
    }

    @Override
    public long countWithBestWaveAbove(String mapId, int bestWave) {
        return scoreJpaRepository.countByMapIdAndPlayer_GuestFalseAndBestWaveGreaterThan(mapId, bestWave);
    }

    private static MapScore toScore(PlayerMapScoreEntity score) {
        return new MapScore(score.getPlayer().getId(), score.getPlayer().getUsername(), score.getBestWave());
    }
}
