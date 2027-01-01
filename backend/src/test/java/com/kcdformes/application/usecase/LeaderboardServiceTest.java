package com.kcdformes.application.usecase;

import com.kcdformes.testing.InMemoryPlayers;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.tuple;

class LeaderboardServiceTest {

    private final InMemoryPlayers players = new InMemoryPlayers();
    private final LeaderboardService leaderboardService = new LeaderboardService(players, players.mapScores());

    private UUID alice;
    private UUID carol;

    @BeforeEach
    void setUp() {
        carol = players.add("carol", 4);
        players.add("bob", 12);
        alice = players.add("alice", 17);
    }

    @Test
    @DisplayName("Classement global : par meilleure vague, rangs 1 à n")
    void globalLeaderboard_ranksPlayers() {
        var result = leaderboardService.getLeaderboard(alice, null, 10);

        assertThat(result.top()).extracting("rank", "username", "bestWave")
                .containsExactly(tuple(1, "alice", 17), tuple(2, "bob", 12), tuple(3, "carol", 4));
        assertThat(result.me().rank()).isEqualTo(1);
    }

    @Test
    @DisplayName("Un joueur hors du top reçoit quand même son rang")
    void playerOutsideTop_getsOwnRank() {
        var result = leaderboardService.getLeaderboard(carol, "global", 2);

        assertThat(result.top()).hasSize(2);
        assertThat(result.me()).extracting("rank", "username", "bestWave").containsExactly(3, "carol", 4);
    }

    @Test
    @DisplayName("Classement d'une carte : seulement ses joueurs, avec leur score sur cette carte")
    void mapLeaderboard_usesScoresOfThatMap() {
        players.mapScores().save(carol, "spring", 9);
        players.mapScores().save(alice, "autumn", 15);

        var result = leaderboardService.getLeaderboard(alice, "spring", 10);

        assertThat(result.top()).extracting("rank", "username", "bestWave").containsExactly(tuple(1, "carol", 9));
        assertThat(result.me()).as("alice n'a jamais joué cette carte").isNull();
        assertThat(leaderboardService.getLeaderboard(carol, "spring", 10).me().rank()).isEqualTo(1);
    }

    @Test
    @DisplayName("Le total compte tous les classés, pas seulement ceux du top")
    void total_countsEveryRankedPlayer() {
        players.mapScores().save(carol, "spring", 9);

        assertThat(leaderboardService.getLeaderboard(carol, "global", 2).total()).isEqualTo(3);
        assertThat(leaderboardService.getLeaderboard(carol, "spring", 2).total()).isEqualTo(1);
    }

    @Test
    @DisplayName("Un compte qui n'a encore atteint aucune vague n'est pas classé")
    void playerWithoutWave_isNotRanked() {
        UUID newcomer = players.add("nouveau", 0);

        var result = leaderboardService.getLeaderboard(newcomer, "global", 20);

        assertThat(result.top()).extracting("username").containsExactly("alice", "bob", "carol");
        assertThat(result.total()).isEqualTo(3);
        assertThat(result.me()).isNull();
    }

    @Test
    @DisplayName("La limite demandée est bornée à 50")
    void requestedLimit_isCapped() {
        for (int i = 0; i < 60; i++) players.add("joueur" + i, 1);

        assertThat(leaderboardService.getLeaderboard(alice, null, 9999).top()).hasSize(50);
        assertThat(leaderboardService.getLeaderboard(alice, null, 0).top()).hasSize(1);
    }

    @Test
    @DisplayName("Un invité n'est classé nulle part et ne fait perdre aucun rang")
    void guest_isNeverRanked() {
        UUID guest = players.addGuest("Invité-1", 99);
        players.mapScores().save(guest, "spring", 99);
        players.mapScores().save(alice, "spring", 9);

        for (String scope : new String[]{"global", "spring"}) {
            assertThat(leaderboardService.getLeaderboard(alice, scope, 10).top())
                    .extracting("username").doesNotContain("Invité-1");
            assertThat(leaderboardService.getLeaderboard(alice, scope, 10).me().rank()).isEqualTo(1);
            assertThat(leaderboardService.getLeaderboard(guest, scope, 10).me()).isNull();
            assertThat(leaderboardService.getLeaderboard(alice, scope, 10).total()).as("total " + scope)
                    .isEqualTo("global".equals(scope) ? 3 : 1);
        }
    }
}
