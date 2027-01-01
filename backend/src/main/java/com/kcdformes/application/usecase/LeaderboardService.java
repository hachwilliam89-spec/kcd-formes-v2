package com.kcdformes.application.usecase;

import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.port.in.query.GetLeaderboardUseCase;
import com.kcdformes.domain.port.out.MapScoreRepository;
import com.kcdformes.domain.port.out.MapScoreRepository.MapScore;
import com.kcdformes.domain.port.out.PlayerRepository;
import com.kcdformes.domain.port.out.PlayerRepository.PlayerData;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/**
 * Rang du top = position dans la liste triée (nom en départage). Rang de `me` =
 * 1 + nombre de joueurs strictement meilleurs. L'écart possible entre ex æquo est
 * assumé plutôt que de calculer un rang par ligne. Un invité consulte le classement
 * sans y figurer : son `me` est null.
 */
@Service
public class LeaderboardService implements GetLeaderboardUseCase {

    /** Borne haute du top demandable : un leaderboard n'est pas un export de la table players. */
    private static final int MAX_LIMIT = 50;

    /** Un compte jamais monté au-dessus n'a pas encore joué : il n'est pas classé. */
    private static final int UNRANKED_WAVE = 0;

    private final PlayerRepository playerRepository;
    private final MapScoreRepository mapScoreRepository;

    public LeaderboardService(PlayerRepository playerRepository, MapScoreRepository mapScoreRepository) {
        this.playerRepository = playerRepository;
        this.mapScoreRepository = mapScoreRepository;
    }

    @Override
    @Transactional(readOnly = true)
    public LeaderboardResult getLeaderboard(UUID requestingPlayerId, String mapId, int limit) {
        int cappedLimit = Math.max(1, Math.min(limit, MAX_LIMIT));
        boolean global = mapId == null || mapId.isBlank() || "global".equalsIgnoreCase(mapId);
        return global
                ? globalLeaderboard(requestingPlayerId, cappedLimit)
                : mapLeaderboard(requestingPlayerId, MapCatalog.normalize(mapId), cappedLimit);
    }

    private LeaderboardResult globalLeaderboard(UUID requestingPlayerId, int limit) {
        List<LeaderboardEntry> top = new ArrayList<>();
        for (PlayerData player : playerRepository.findTopByBestWave(limit)) {
            if (player.bestWave() <= UNRANKED_WAVE) {
                break; // la liste est triée : les suivants n'ont pas joué non plus
            }
            top.add(new LeaderboardEntry(top.size() + 1, player.id(), player.username(), player.bestWave()));
        }
        LeaderboardEntry me = playerRepository.findById(requestingPlayerId)
                .filter(player -> !player.guest())
                .filter(player -> player.bestWave() > UNRANKED_WAVE)
                .map(player -> new LeaderboardEntry(
                        (int) playerRepository.countWithBestWaveAbove(player.bestWave()) + 1,
                        player.id(), player.username(), player.bestWave()))
                .orElse(null);
        return new LeaderboardResult(top, me, playerRepository.countWithBestWaveAbove(UNRANKED_WAVE));
    }

    /** `me` est null si le joueur n'a jamais joué cette carte, ou s'il est invité. */
    private LeaderboardResult mapLeaderboard(UUID requestingPlayerId, String mapId, int limit) {
        List<LeaderboardEntry> top = new ArrayList<>();
        for (MapScore score : mapScoreRepository.findTop(mapId, limit)) {
            if (score.bestWave() <= UNRANKED_WAVE) {
                break;
            }
            top.add(new LeaderboardEntry(top.size() + 1, score.playerId(), score.username(), score.bestWave()));
        }
        LeaderboardEntry me = playerRepository.findById(requestingPlayerId)
                .filter(player -> !player.guest())
                .flatMap(player -> mapScoreRepository.find(player.id(), mapId))
                .filter(score -> score.bestWave() > UNRANKED_WAVE)
                .map(score -> new LeaderboardEntry(
                        (int) mapScoreRepository.countWithBestWaveAbove(mapId, score.bestWave()) + 1,
                        score.playerId(), score.username(), score.bestWave()))
                .orElse(null);
        return new LeaderboardResult(top, me, mapScoreRepository.countWithBestWaveAbove(mapId, UNRANKED_WAVE));
    }
}
