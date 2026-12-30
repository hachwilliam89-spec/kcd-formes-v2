package com.kcdformes.domain.model;

import com.kcdformes.domain.exception.BonusChoicePendingException;
import com.kcdformes.domain.exception.GameAlreadyFinishedException;
import com.kcdformes.domain.exception.InsufficientGoldException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatCode;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class GameTest {

    private static final OffsetDateTime NOW = OffsetDateTime.parse("2026-12-27T12:00:00Z");

    private final UUID playerId = UUID.randomUUID();
    private final Castle castle = new Castle(playerId, "Test");
    private final GameMap map = MapCatalog.buildMap("desert");

    private Game gameAtWave(int waveNumber) {
        return new Game(UUID.randomUUID(), playerId, castle, "desert", 42L, Game.ModePartie.SURVIE,
                new Game.Progress(GameStatus.IN_PROGRESS, waveNumber, 250, 0, false, null));
    }

    private Game gameWithPendingBonus() {
        Game game = gameAtWave(4);
        game.completeWave(0, NOW);
        return game;
    }

    @Test
    @DisplayName("Une partie Histoire refuse une vague de Survie sans avancer")
    void refuserVagueSurvieEnHistoire() {
        Game partie = new Game(UUID.randomUUID(), playerId, castle, "desert", 42L, Game.ModePartie.HISTOIRE,
                new Game.Progress(GameStatus.IN_PROGRESS, 0, 250, 0, false, null));

        assertThatThrownBy(partie::verifierVagueSurvie).isInstanceOf(IllegalArgumentException.class);
        assertThat(partie.getWaveNumber()).isZero();
    }

    @Test
    @DisplayName("Dépense : or débité, ou refus sans rien débiter si le solde ne suffit pas")
    void spendGold() {
        Game game = gameAtWave(0);

        game.spendGold(200);
        assertThat(game.getGold()).isEqualTo(50);

        assertThatThrownBy(() -> game.spendGold(51)).isInstanceOf(InsufficientGoldException.class);
        assertThat(game.getGold()).isEqualTo(50);
    }

    @Test
    @DisplayName("Vague terminée : numéro et or avancent, la partie continue")
    void completeWave_advancesGame() {
        Game game = gameAtWave(2);

        game.completeWave(30, NOW);

        assertThat(game.getWaveNumber()).isEqualTo(3);
        assertThat(game.getGold()).isEqualTo(280);
        assertThat(game.getGoldEarned()).isEqualTo(30);
        assertThat(game.availableBonuses()).isEmpty();
        assertThat(game.getEndedAt()).isNull();
        assertThatCode(game::requireInProgress).doesNotThrowAnyException();
        assertThatCode(game::requireNoPendingBonus).doesNotThrowAnyException();
    }

    @Test
    @DisplayName("Château tombé : défaite horodatée, plus aucune action possible")
    void completeWave_castleDestroyed_endsGame() {
        Game game = gameAtWave(2);
        castle.takeDamage(Castle.MAX_HP);

        game.completeWave(0, NOW);

        assertThat(game.getStatus()).isEqualTo(GameStatus.DEFEAT);
        assertThat(game.getEndedAt()).isEqualTo(NOW);
        assertThatThrownBy(game::requireInProgress).isInstanceOf(GameAlreadyFinishedException.class);
    }

    @Test
    @DisplayName("Toutes les 5 vagues : un bonus à choisir avant de continuer")
    void fifthWave_requiresBonusChoice() {
        Game game = gameWithPendingBonus();

        assertThat(game.availableBonuses()).containsExactly(BonusType.values());
        assertThatThrownBy(game::requireNoPendingBonus).isInstanceOf(BonusChoicePendingException.class);
    }

    @Test
    @DisplayName("Pas de palier de bonus quand la 5e vague est perdue")
    void fifthWaveLost_offersNoBonus() {
        castle.takeDamage(Castle.MAX_HP);

        assertThat(gameWithPendingBonus().isAwaitingBonusChoice()).isFalse();
    }

    @Test
    @DisplayName("Bonus d'or : proportionnel à la vague atteinte, et choisi une seule fois")
    void goldBonus_scalesWithWaveAndIsConsumed() {
        Game game = gameWithPendingBonus();

        game.chooseBonus(BonusType.GOLD_INJECTION, map);

        assertThat(game.getGold()).isEqualTo(250 + 5 * 40);
        assertThatThrownBy(() -> game.chooseBonus(BonusType.GOLD_INJECTION, map))
                .isInstanceOf(IllegalStateException.class);
    }

    @Test
    @DisplayName("Bonus de réparation : château ou tours remis à neuf")
    void repairBonuses_restoreStructures() {
        Tower tower = new Tower(TowerType.ARCHER, 5, 5);
        tower.takeSiegeDamage(10);
        map.placeTower(tower);
        castle.takeDamage(40);

        gameWithPendingBonus().chooseBonus(BonusType.CASTLE_REPAIR, map);
        assertThat(castle.getHp()).isEqualTo(Castle.MAX_HP);
        assertThat(tower.getHp()).isLessThan(tower.getMaxHp());

        gameWithPendingBonus().chooseBonus(BonusType.TOWER_REPAIR, map);
        assertThat(tower.getHp()).isEqualTo(tower.getMaxHp());
    }

    @Test
    @DisplayName("Chute à la vague 4, trois vagues au palais, puis retour avec l’XP antérieure")
    void blessureNormale() {
        var partie = new Game(UUID.randomUUID(), playerId, castle, "desert", 42L, Game.ModePartie.HISTOIRE,
                new Game.Progress(GameStatus.IN_PROGRESS, 3, 250, 0, false, null));
        var profil = partie.preparerMission("zahir", 4, true);
        var recrue = new Recrue("zahir", 7, 12.5, 3, 0, true);
        partie.terminerVagueMission(0, NOW, recrue.apresSortie(0, 10, true, partie.getDifficulte()));
        for (int numero = 5; numero <= 7; numero++) {
            int vague = numero;
            assertThatThrownBy(() -> partie.preparerMission("zahir", vague, true))
                    .isInstanceOf(IllegalArgumentException.class);
            assertThatThrownBy(() -> partie.preparerMission("zahir", vague - 1, false))
                    .isInstanceOf(IllegalArgumentException.class);
            assertThat(partie.getRecrue().indisponibilite()).isEqualTo(8 - numero);
            assertThat(partie.getRecrue().xp()).isEqualTo(3);
            partie.preparerMission("zahir", vague, false);
            partie.terminerVagueMission(0, NOW, partie.getRecrue().auPalais(profil));
        }
        assertThat(partie.preparerMission("zahir", 8, true)).isEqualTo(profil);
        assertThat(partie.getRecrue()).isEqualTo(new Recrue("zahir", profil.pvMax(), null, 3, 0, true));
    }

    @Test
    @DisplayName("Le palais doit survivre à la dixième vague pour gagner, sans palier")
    void bilanSolkar() {
        for (boolean detruit : List.of(false, true)) {
            var partie = new Game(UUID.randomUUID(), playerId, castle, "desert", 42L, Game.ModePartie.HISTOIRE,
                    new Game.Progress(GameStatus.IN_PROGRESS, 9, 250, 0, false, null));
            if (detruit) {
                castle.takeDamage(Castle.MAX_HP);
            }
            partie.terminerVagueMission(0, NOW, Recrue.nouvelle(ProfilHeros.ZAHIR));
            assertThat(partie.getStatus()).isEqualTo(detruit ? GameStatus.DEFEAT : GameStatus.MISSION_ACCOMPLIE);
            assertThat(partie.isAwaitingBonusChoice()).isFalse();
            assertThat(partie.getEndedAt()).isEqualTo(NOW);
        }
    }

    @Test
    @DisplayName("En escouade, la fermeture gagne même avant la dixième vague et la chute du palais prime")
    void fermetureSolkar() {
        for (int frappes : List.of(3, 4)) {
            var partie = new Game(UUID.randomUUID(), playerId, castle, "desert", 42L, Game.ModePartie.HISTOIRE,
                    new Game.Progress(GameStatus.IN_PROGRESS, frappes == 3 ? 9 : 8, 250, 0, false, null));
            partie.terminerEscouade(0, NOW, partie.effectif(), new SeuilSolkar(frappes));
            assertThat(partie.getStatus()).isEqualTo(frappes == 3 ? GameStatus.DEFEAT : GameStatus.MISSION_ACCOMPLIE);
            assertThat(partie.getEndedAt()).isEqualTo(NOW);
            assertThat(partie.isAwaitingBonusChoice()).isFalse();
        }
        var perdue = new Game(UUID.randomUUID(), playerId, castle, "desert", 42L, Game.ModePartie.HISTOIRE,
                new Game.Progress(GameStatus.IN_PROGRESS, 9, 250, 0, false, null));
        castle.takeDamage(Castle.MAX_HP);
        perdue.terminerEscouade(0, NOW, perdue.effectif(), new SeuilSolkar(4));
        assertThat(perdue.getStatus()).isEqualTo(GameStatus.DEFEAT);
    }
}
