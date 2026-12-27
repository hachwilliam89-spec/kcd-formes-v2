package com.kcdformes.application.usecase;

import com.kcdformes.domain.model.BonusType;
import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.TowerType;
import com.kcdformes.domain.model.match.Match;
import com.kcdformes.domain.model.match.MatchGameState;
import com.kcdformes.domain.model.match.MatchMode;
import com.kcdformes.domain.model.match.MatchStatus;
import com.kcdformes.domain.model.match.SendCatalog;
import com.kcdformes.domain.port.out.MatchBroadcaster;
import com.kcdformes.domain.service.MatchEngine;
import com.kcdformes.domain.service.PathfindingService;
import com.kcdformes.infrastructure.persistence.repository.InMemoryMatchRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;

/** Lobby et actions des joueurs en multijoueur : ce que le serveur accepte ou refuse. */
class MatchServiceTest {

    private final UUID host = UUID.randomUUID();
    private final UUID guest = UUID.randomUUID();
    private final UUID stranger = UUID.randomUUID();

    private final InMemoryMatchRepository matches = new InMemoryMatchRepository();
    private final MatchBroadcaster broadcaster = mock(MatchBroadcaster.class);
    private final PathfindingService pathfinding = new PathfindingService();
    private final MatchService matchService =
            new MatchService(matches, broadcaster, new MatchEngine(pathfinding), pathfinding);

    private Match lobby(MatchMode mode) {
        Match match = matchService.createMatch(host, "hôte", mode, "desert");
        return matchService.join(match.getCode(), guest, "invité");
    }

    private Match running(MatchMode mode) {
        Match match = lobby(mode);
        matchService.setReady(match.getId(), host, true);
        matchService.setReady(match.getId(), guest, true);
        return matchService.startGame(match.getId(), host);
    }

    @Test
    @DisplayName("On rejoint une partie par son code, sans tenir compte de la casse ni des espaces")
    void join_acceptsCodeAsTyped() {
        Match match = matchService.createMatch(host, "hôte", MatchMode.COOP, "desert");

        matchService.join(" " + match.getCode().toLowerCase() + " ", guest, "invité");

        assertThat(match.getPlayers()).hasSize(2);
        assertThatThrownBy(() -> matchService.join(match.getCode(), stranger, "intrus")).hasMessage("Partie pleine");
        assertThatThrownBy(() -> matchService.join("????", stranger, "intrus"))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    @DisplayName("La partie ne démarre que si les deux joueurs sont prêts, à la demande d'un membre")
    void startGame_requiresEveryoneReady() {
        Match match = lobby(MatchMode.COOP);
        matchService.setReady(match.getId(), host, true);
        assertThatThrownBy(() -> matchService.startGame(match.getId(), host)).isInstanceOf(IllegalStateException.class);

        matchService.setReady(match.getId(), guest, true);
        assertThatThrownBy(() -> matchService.startGame(match.getId(), stranger))
                .isInstanceOf(IllegalArgumentException.class);

        matchService.startGame(match.getId(), guest);
        assertThat(match.getStatus()).isEqualTo(MatchStatus.RUNNING);
    }

    @Test
    @DisplayName("Coop : or et plateau communs ; versus : chacun le sien")
    void placeTower_targetsTheRightBoard() {
        Match coop = running(MatchMode.COOP);
        matchService.placeTower(coop.getId(), guest, "ARCHER", 5, 5);
        assertThat(coop.getGameState().map.getTowers()).hasSize(1);
        assertThat(coop.getGameState().gold).isEqualTo(250 - TowerType.ARCHER.baseCost);

        Match versus = running(MatchMode.VERSUS);
        matchService.placeTower(versus.getId(), guest, "ARCHER", 5, 5);
        assertThat(versus.getPlayerState(guest).map.getTowers()).hasSize(1);
        assertThat(versus.getPlayerState(host).map.getTowers()).isEmpty();
        assertThat(versus.getPlayerState(host).gold).isEqualTo(250);
    }

    @ParameterizedTest(name = "{0} en ({1}, {2})")
    @CsvSource({
            "ARCHER, 5, 3",    // sur la route
            "ARCHER, 99, 5",   // hors de la carte
            "WALL, 5, 5",      // un mur ne se pose que sur la route
            "DONJON, 5, 5"     // type inconnu
    })
    @DisplayName("Pose interdite : refusée sans rien débiter")
    void placeTower_invalid_costsNothing(String type, int x, int y) {
        Match match = running(MatchMode.COOP);

        assertThatThrownBy(() -> matchService.placeTower(match.getId(), host, type, x, y))
                .isInstanceOf(RuntimeException.class);

        assertThat(match.getGameState().map.getTowers()).isEmpty();
        assertThat(match.getGameState().gold).isEqualTo(250);
    }

    @Test
    @DisplayName("Pose refusée : case occupée, or insuffisant, joueur étranger ou partie non démarrée")
    void placeTower_refusals() {
        Match match = running(MatchMode.COOP);
        matchService.placeTower(match.getId(), host, "ARCHER", 5, 5);
        assertThatThrownBy(() -> matchService.placeTower(match.getId(), guest, "ARCHER", 5, 5))
                .hasMessage("Case déjà occupée");
        assertThatThrownBy(() -> matchService.placeTower(match.getId(), stranger, "ARCHER", 6, 5))
                .hasMessage("Joueur non membre de ce match");

        match.getGameState().gold = 0;
        assertThatThrownBy(() -> matchService.placeTower(match.getId(), host, "ARCHER", 6, 5))
                .hasMessage("Or insuffisant");

        Match waiting = lobby(MatchMode.COOP);
        assertThatThrownBy(() -> matchService.placeTower(waiting.getId(), host, "ARCHER", 5, 5))
                .hasMessage("La partie n'est pas en cours");
    }

    @Test
    @DisplayName("Versus : un envoi coûte de l'or, augmente le revenu et arrive chez l'adversaire")
    void sendCreep_reachesOpponent() {
        Match match = running(MatchMode.VERSUS);
        MatchGameState mine = match.getPlayerState(host);

        matchService.sendCreep(match.getId(), host, "ORC");

        assertThat(mine.gold).isEqualTo(250 - SendCatalog.cost(EnemyType.ORC));
        assertThat(mine.income).isEqualTo(SendCatalog.income(EnemyType.ORC));
        assertThat(mine.incomingSends).isEmpty();
        assertThat(match.getPlayerState(guest).incomingSends).containsExactly(EnemyType.ORC);
    }

    @Test
    @DisplayName("Envoi refusé : trop cher, inconnu, ou hors versus")
    void sendCreep_refusals() {
        Match versus = running(MatchMode.VERSUS);
        assertThatThrownBy(() -> matchService.sendCreep(versus.getId(), host, "BOSS_WARLORD"))
                .hasMessage("Or insuffisant");
        assertThatThrownBy(() -> matchService.sendCreep(versus.getId(), host, "DRAGON"))
                .isInstanceOf(IllegalArgumentException.class);
        assertThat(versus.getPlayerState(guest).incomingSends).isEmpty();

        Match coop = running(MatchMode.COOP);
        assertThatThrownBy(() -> matchService.sendCreep(coop.getId(), host, "GOBLIN"))
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    @DisplayName("Bonus : applicable seulement s'il a été gagné, et une seule fois")
    void chooseBonus_consumesPendingBonus() {
        Match match = running(MatchMode.COOP);
        MatchGameState board = match.getGameState();
        board.castleHp = 40;
        board.pendingBonuses = 1;

        matchService.chooseBonus(match.getId(), guest, BonusType.CASTLE_REPAIR.name());

        assertThat(board.castleHp).isEqualTo(board.castleMaxHp);
        assertThatThrownBy(() -> matchService.chooseBonus(match.getId(), guest, BonusType.CASTLE_REPAIR.name()))
                .hasMessage("Aucun bonus disponible");
    }

    @Test
    @DisplayName("Chat : réservé aux membres, texte nettoyé et borné à 300 caractères")
    void sendChat_isBoundedAndMembersOnly() {
        Match match = lobby(MatchMode.COOP);

        matchService.sendChat(match.getId(), host, "hôte", "  " + "a".repeat(400) + "  ");
        verify(broadcaster).broadcastChat(match, host.toString(), "hôte", "a".repeat(300));

        assertThatThrownBy(() -> matchService.sendChat(match.getId(), stranger, "intrus", "coucou"))
                .isInstanceOf(IllegalArgumentException.class);
        matchService.sendChat(match.getId(), guest, "invité", "   ");
        verify(broadcaster, never()).broadcastChat(any(), any(), eq("invité"), any());
    }

    @Test
    @DisplayName("Le match disparaît quand le dernier joueur le quitte")
    void leave_lastPlayer_deletesMatch() {
        Match match = lobby(MatchMode.COOP);

        matchService.leave(match.getId(), host);
        assertThat(matches.findById(match.getId())).isPresent();

        matchService.leave(match.getId(), guest);
        assertThat(matches.findById(match.getId())).isEmpty();
        assertThat(matches.findByCode(match.getCode())).isEmpty();
    }
}
