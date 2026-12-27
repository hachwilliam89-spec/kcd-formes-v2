package com.kcdformes.infrastructure.scheduler;

import com.kcdformes.application.usecase.MatchCommandService;
import com.kcdformes.application.usecase.MatchService;
import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.model.match.Match;
import com.kcdformes.domain.model.match.MatchGameState;
import com.kcdformes.domain.model.match.MatchMode;
import com.kcdformes.domain.model.match.MatchPlayer;
import com.kcdformes.domain.model.match.MatchStatus;
import com.kcdformes.domain.port.out.MatchBroadcaster;
import com.kcdformes.domain.service.MatchEngine;
import com.kcdformes.domain.service.PathfindingService;
import com.kcdformes.infrastructure.persistence.repository.InMemoryMatchRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;

/** Boucle serveur du multijoueur : avance des parties, fin de partie et désignation du vainqueur. */
class MatchTickerTest {

    private final InMemoryMatchRepository matches = new InMemoryMatchRepository();
    private final PathfindingService pathfinding = new PathfindingService();
    private final MatchEngine engine = new MatchEngine(pathfinding);
    private final MatchBroadcaster broadcaster = mock(MatchBroadcaster.class);
    private final MatchTicker ticker = new MatchTicker(
            matches, new MatchCommandService(broadcaster, pathfinding), engine, broadcaster);

    private final UUID host = UUID.randomUUID();
    private final UUID guest = UUID.randomUUID();

    private Match running(MatchMode mode) {
        Match match = new Match(UUID.randomUUID(), "ABCD", mode);
        match.addPlayer(new MatchPlayer(host, "hôte"));
        match.addPlayer(new MatchPlayer(guest, "invité"));
        if (mode == MatchMode.COOP) {
            match.setGameState(newBoard());
        } else {
            match.setPlayerState(host, newBoard());
            match.setPlayerState(guest, newBoard());
        }
        match.setStatus(MatchStatus.RUNNING);
        return matches.save(match);
    }

    private MatchGameState newBoard() {
        return engine.start(MapCatalog.buildMap("desert"));
    }

    @Test
    @DisplayName("Chaque tick avance la partie et diffuse son état")
    void tick_advancesAndBroadcasts() {
        Match match = running(MatchMode.COOP);

        ticker.tick();

        assertThat(match.getGameState().tick).isEqualTo(1);
        assertThat(match.getStatus()).isEqualTo(MatchStatus.RUNNING);
        verify(broadcaster).broadcastGame(match);
    }

    @Test
    @DisplayName("Coop : la partie finit quand le château commun tombe, et n'avance plus")
    void coop_endsWhenCastleFalls() {
        Match match = running(MatchMode.COOP);
        match.getGameState().castleHp = 0;

        ticker.tick();
        ticker.tick();

        assertThat(match.getStatus()).isEqualTo(MatchStatus.FINISHED);
        assertThat(match.getGameState().tick).isEqualTo(1);
        verify(broadcaster).broadcastState(match);
    }

    @Test
    @DisplayName("Versus : le dernier château debout gagne")
    void versus_lastCastleStandingWins() {
        Match match = running(MatchMode.VERSUS);
        match.getPlayerState(host).castleHp = 0;
        match.getPlayerState(host).enemiesKilled = 100;

        ticker.tick();

        assertThat(match.getStatus()).isEqualTo(MatchStatus.FINISHED);
        assertThat(match.getWinnerId()).isEqualTo(guest);
    }

    @Test
    @DisplayName("Versus : châteaux tombés au même tick, le plus d'ennemis tués l'emporte")
    void versus_simultaneousFall_isDecidedByKills() {
        Match match = running(MatchMode.VERSUS);
        match.getPlayerState(host).castleHp = 0;
        match.getPlayerState(guest).castleHp = 0;
        match.getPlayerState(host).enemiesKilled = 3;
        match.getPlayerState(guest).enemiesKilled = 7;

        ticker.tick();

        assertThat(match.getWinnerId()).isEqualTo(guest);
    }

    @Test
    @DisplayName("Des tours posées pendant que la boucle tourne ne la font jamais échouer")
    void placementsDuringTicks_neverBreakTheLoop() throws InterruptedException {
        MatchService matchService = new MatchService(matches, broadcaster, engine);
        for (int round = 0; round < 50; round++) {
            Match match = running(MatchMode.COOP);
            match.getGameState().gold = 1_000_000;
            // Château imprenable : une partie finie ne serait plus diffusée, et fausserait le compte.
            match.getGameState().castleHp = Integer.MAX_VALUE;
            Thread player = new Thread(() -> placeEverywhere(matchService, match));
            player.start();
            int ticks = 0;
            while (player.isAlive()) {
                ticker.tick();
                ticks++;
            }
            ticker.tick();
            // La diffusion suit le calcul du tick : il en manquerait une si un tick avait échoué.
            verify(broadcaster, times(ticks + 1)).broadcastGame(match);
            matches.delete(match.getId());
        }
    }

    private void placeEverywhere(MatchService matchService, Match match) {
        for (int x = 0; x < match.getGameState().map.getWidth(); x++) {
            for (int y = 0; y < match.getGameState().map.getHeight(); y++) {
                try {
                    matchService.placeTower(match.getId(), host, "ARCHER", x, y);
                } catch (IllegalStateException queueFull) {
                    Thread.yield();
                }
            }
        }
    }

    @Test
    @DisplayName("Une partie en erreur n'empêche pas les autres d'avancer")
    void failingMatch_doesNotFreezeOthers() {
        Match broken = running(MatchMode.COOP);
        Match healthy = running(MatchMode.COOP);
        doThrow(new IllegalStateException("panne")).when(broadcaster).broadcastGame(broken);

        ticker.tick();

        assertThat(healthy.getGameState().tick).isEqualTo(1);
        verify(broadcaster).broadcastGame(healthy);
    }
}
