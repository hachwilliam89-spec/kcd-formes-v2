package com.kcdformes.application.usecase;

import com.kcdformes.domain.exception.GameAlreadyFinishedException;
import com.kcdformes.domain.exception.InsufficientGoldException;
import com.kcdformes.domain.exception.TowerNotUnlockedException;
import com.kcdformes.domain.model.BonusType;
import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.model.TargetingMode;
import com.kcdformes.domain.model.Tower;
import com.kcdformes.domain.model.TowerType;
import com.kcdformes.domain.port.in.command.ChooseBonusUseCase.ChooseBonusCommand;
import com.kcdformes.domain.port.in.command.PlaceTowerUseCase.PlaceTowerCommand;
import com.kcdformes.domain.port.in.command.SetTargetingModeUseCase.SetTargetingModeCommand;
import com.kcdformes.domain.port.in.command.StartWaveUseCase.StartWaveCommand;
import com.kcdformes.domain.port.in.command.StartWaveUseCase.StartWaveResult;
import com.kcdformes.domain.port.in.command.UpgradeTowerUseCase.UpgradeTowerCommand;
import com.kcdformes.domain.port.in.query.GetGameStateUseCase.GameStateResult;
import com.kcdformes.domain.port.out.GameRepository.NewGame;
import com.kcdformes.domain.port.out.MapScoreRepository.MapScore;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.CombatHeros.TickHeros;
import com.kcdformes.domain.service.PathfindingService;
import com.kcdformes.domain.service.WaveFactory;
import com.kcdformes.domain.service.WaveSimulationService;
import com.kcdformes.testing.InMemoryGameRepository;
import com.kcdformes.testing.InMemoryPlayers;
import org.assertj.core.api.ThrowableAssert.ThrowingCallable;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Use cases du solo avec les vraies règles du domaine et des dépôts en mémoire. */
class GameServiceTest {

    private static final int ARCHER_COST = TowerType.ARCHER.baseCost;

    private final InMemoryGameRepository games = new InMemoryGameRepository();
    private final InMemoryPlayers players = new InMemoryPlayers();
    private final PathfindingService pathfinding = new PathfindingService();
    private final GameService gameService = new GameService(games, players, players.mapScores(),
            pathfinding, new WaveFactory(), new WaveSimulationService(pathfinding));

    private UUID ownerId;
    private UUID gameId;

    @BeforeEach
    void setUp() {
        ownerId = players.add("kim", 0);
        gameId = gameService.createGame(ownerId, "Test", "desert");
    }

    private Game game() {
        return games.findById(gameId).orElseThrow();
    }

    private Tower placeArcher() {
        return gameService.placeTower(new PlaceTowerCommand(gameId, ownerId, TowerType.ARCHER, 5, 5));
    }

    /** Toutes les actions possibles sur la partie, demandées par ce joueur. */
    private List<ThrowingCallable> actionsBy(UUID playerId) {
        UUID towerId = UUID.randomUUID();
        return List.of(
                () -> gameService.placeTower(new PlaceTowerCommand(gameId, playerId, TowerType.ARCHER, 5, 5)),
                () -> gameService.upgradeTower(new UpgradeTowerCommand(gameId, playerId, towerId)),
                () -> gameService.setTargetingMode(
                        new SetTargetingModeCommand(gameId, playerId, towerId, TargetingMode.FIRST)),
                () -> gameService.startWave(new StartWaveCommand(gameId, playerId)),
                () -> gameService.jouerMission(gameId, playerId, Ordre.DEPLOYER),
                () -> gameService.chooseBonus(new ChooseBonusCommand(gameId, playerId, BonusType.GOLD_INJECTION)));
    }

    @Test
    @DisplayName("La partie d'un autre joueur répond comme une partie inexistante")
    void otherPlayersGame_isReportedAsNotFound() {
        UUID intruderId = players.add("intrus", 0);

        assertThat(actionsBy(intruderId)).allSatisfy(action -> assertThatThrownBy(action)
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("Game not found: " + gameId));
        assertThatThrownBy(() -> gameService.getGameState(gameId, intruderId))
                .hasMessage("Game not found: " + gameId);
        assertThatThrownBy(() -> gameService.getNextWavePreview(gameId, intruderId))
                .hasMessage("Game not found: " + gameId);
    }

    @Test
    @DisplayName("Partie perdue : toutes les actions sont refusées")
    void finishedGame_rejectsEveryAction() {
        game().getCastle().takeDamage(Castle.MAX_HP);
        game().completeWave(0, OffsetDateTime.now());

        assertThat(actionsBy(ownerId)).allSatisfy(action ->
                assertThatThrownBy(action).isInstanceOf(GameAlreadyFinishedException.class));
    }

    @Test
    @DisplayName("Compte inconnu : aucune partie créée")
    void createGame_unknownPlayer_isRejected() {
        assertThatThrownBy(() -> gameService.createGame(UUID.randomUUID(), "Test", "desert"))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    @DisplayName("Pose : la tour est sur la carte et son coût débité")
    void placeTower_debitsGold() {
        Tower tower = placeArcher();

        GameStateResult state = gameService.getGameState(gameId, ownerId);
        assertThat(state.map().getTowers()).containsExactly(tower);
        assertThat(state.gold()).isEqualTo(Game.STARTING_GOLD - ARCHER_COST);
    }

    @Test
    @DisplayName("Pose refusée par le terrain ou faute d'or : rien n'est débité ni posé")
    void placeTower_refused_costsNothing() {
        assertThatThrownBy(() -> gameService.placeTower(
                new PlaceTowerCommand(gameId, ownerId, TowerType.ARCHER, 5, 3))).isInstanceOf(RuntimeException.class);
        assertThat(game().getGold()).isEqualTo(Game.STARTING_GOLD);

        game().spendGold(Game.STARTING_GOLD - 1);
        assertThatThrownBy(this::placeArcher).isInstanceOf(InsufficientGoldException.class);
        assertThat(games.findMapByGameId(gameId).orElseThrow().getTowers()).isEmpty();
        assertThat(game().getGold()).isEqualTo(1);
    }

    @Test
    @DisplayName("Tour verrouillée : refusée tant que le compte n'a pas atteint la vague requise")
    void placeTower_requiresUnlockedType() {
        var command = new PlaceTowerCommand(gameId, ownerId, TowerType.BALLISTA, 5, 5);
        assertThatThrownBy(() -> gameService.placeTower(command)).isInstanceOf(TowerNotUnlockedException.class);

        players.updateBestWave(ownerId, TowerType.BALLISTA.unlockWave);
        assertThat(gameService.placeTower(command).getType()).isEqualTo(TowerType.BALLISTA);
    }

    @Test
    @DisplayName("Amélioration : prix du niveau courant débité, refusée au niveau maximum")
    void upgradeTower_debitsCurrentLevelCost() {
        Tower tower = placeArcher();
        game().completeWave(1000, OffsetDateTime.now());
        int goldBefore = game().getGold();
        int firstUpgradeCost = tower.getUpgradeCost();
        var command = new UpgradeTowerCommand(gameId, ownerId, tower.getId());

        assertThat(gameService.upgradeTower(command).getLevel()).isEqualTo(2);
        assertThat(game().getGold()).isEqualTo(goldBefore - firstUpgradeCost);

        gameService.upgradeTower(command);
        int goldAtMaxLevel = game().getGold();
        assertThatThrownBy(() -> gameService.upgradeTower(command)).hasMessageContaining("max level");
        assertThat(game().getGold()).isEqualTo(goldAtMaxLevel);
    }

    @Test
    @DisplayName("Mode de ciblage : enregistré gratuitement")
    void setTargetingMode_isFree() {
        Tower tower = placeArcher();
        int goldBefore = game().getGold();

        gameService.setTargetingMode(
                new SetTargetingModeCommand(gameId, ownerId, tower.getId(), TargetingMode.STRONGEST));

        assertThat(games.findMapByGameId(gameId).orElseThrow().getTowerById(tower.getId()).orElseThrow()
                .getTargetingMode()).isEqualTo(TargetingMode.STRONGEST);
        assertThat(game().getGold()).isEqualTo(goldBefore);
    }

    @Test
    @DisplayName("L'aperçu décrit exactement la vague jouée ensuite")
    void preview_matchesNextWave() {
        var preview = gameService.getNextWavePreview(gameId, ownerId);

        StartWaveResult played = gameService.startWave(new StartWaveCommand(gameId, ownerId));

        assertThat(preview.waveNumber()).isEqualTo(played.wave().getNumber()).isEqualTo(1);
        assertThat(played.wave().getEnemies()).extracting(enemy -> enemy.getType()).containsOnlyElementsOf(preview.enemyTypes());
    }

    @Test
    @DisplayName("Vague jouée : or gagné, château et meilleurs scores enregistrés")
    void startWave_recordsResult() {
        placeArcher();
        int goldBefore = game().getGold();

        StartWaveResult result = gameService.startWave(new StartWaveCommand(gameId, ownerId));

        assertThat(game().getGold()).isEqualTo(goldBefore + result.goldEarned());
        assertThat(game().getCastle().getHp()).isEqualTo(result.castleHp());
        assertThat(players.findById(ownerId).orElseThrow().bestWave()).isEqualTo(1);
        assertThat(players.mapScores().find(ownerId, "desert")).map(MapScore::bestWave).contains(1);
    }

    @Test
    @DisplayName("Une vague moins lointaine ne fait pas baisser les meilleurs scores")
    void startWave_neverLowersBestWave() {
        players.updateBestWave(ownerId, 12);
        players.mapScores().save(ownerId, "desert", 9);

        gameService.startWave(new StartWaveCommand(gameId, ownerId));

        assertThat(players.findById(ownerId).orElseThrow().bestWave()).isEqualTo(12);
        assertThat(players.mapScores().find(ownerId, "desert")).map(MapScore::bestWave).contains(9);
    }

    @Test
    @DisplayName("Bonus choisi : appliqué, et la partie peut reprendre")
    void chooseBonus_resumesGame() {
        for (int wave = 0; wave < 5; wave++) game().completeWave(0, OffsetDateTime.now());
        assertThat(gameService.getGameState(gameId, ownerId).availableBonuses()).isNotEmpty();
        game().getCastle().takeDamage(30);

        var result = gameService.chooseBonus(new ChooseBonusCommand(gameId, ownerId, BonusType.CASTLE_REPAIR));

        assertThat(result.castleHp()).isEqualTo(Castle.MAX_HP);
        assertThat(gameService.getGameState(gameId, ownerId).availableBonuses()).isEmpty();
    }

    @Test
    @DisplayName("Zahir au palais, la vague se joue avec les tours seules et clôt la mission")
    void garderAuPalais() {
        placeArcher();
        var resultat = gameService.jouerMission(gameId, ownerId, Ordre.RESTER_AU_PALAIS);
        assertThat(resultat.heros()).isEmpty();
        assertThat(resultat.vague().ticks()).isNotEmpty();
        assertThat(game().getWaveNumber()).isOne();
        assertThat(game().getEndedAt()).isNotNull();
        assertThat(players.mapScores().find(ownerId, "desert")).isEmpty();
    }

    @Test
    @DisplayName("Idriss rejoint la route sous son propre nom avec la frappe simple du prototype")
    void deployerIdriss() {
        var resultat = gameService.jouerMission(gameId, ownerId, Ordre.DEPLOYER, "idriss");

        assertThat(resultat.heros()).extracting(TickHeros::heros).containsOnly("idriss");
        assertThat(resultat.heros().getFirst().pv()).isEqualTo(ProfilHeros.ZAHIR.pvMax());
        var attaque = resultat.heros().stream().filter(TickHeros::debutAttaque).findFirst().orElseThrow();
        var impact = resultat.heros().stream().filter(tick -> tick.impact() != null).findFirst().orElseThrow();
        assertThat(impact.tick()).isEqualTo(attaque.tick() + ProfilHeros.ZAHIR.preparationTicks());
        assertThat(impact.impact().degatsInfliges()).isEqualTo(ProfilHeros.ZAHIR.degats());
        assertThat(impact.impact().riposteEsquivee()).isFalse();
    }

    @Test
    @DisplayName("Une autre carte et une survie déjà commencée refusent la mission")
    void refuserHorsMission() {
        UUID autre = gameService.createGame(ownerId, "Test", "fourche");
        assertThatThrownBy(() -> gameService.jouerMission(autre, ownerId, Ordre.DEPLOYER))
                .isInstanceOf(IllegalArgumentException.class);
        placeArcher();
        gameService.startWave(new StartWaveCommand(gameId, ownerId));
        assertThatThrownBy(() -> gameService.jouerMission(gameId, ownerId, Ordre.DEPLOYER))
                .isInstanceOf(IllegalArgumentException.class);
        assertThat(game().getWaveNumber()).isOne();
    }

    @Test
    @DisplayName("Solkar ignore le record et ouvre le mur à la préparation 6 et la baliste à la 10")
    void verrousSolkar() {
        players.updateBestWave(ownerId, 99);
        gameId = gameService.createGame(ownerId, "Solkar", "desert", Game.ModePartie.HISTOIRE);
        for (TowerType type : List.of(TowerType.WALL, TowerType.BALLISTA)) {
            while (game().nextWaveNumber() < type.unlockWave - 1) {
                game().completeWave(100, OffsetDateTime.now());
            }
            var pose = new PlaceTowerCommand(gameId, ownerId, type, type == TowerType.WALL ? 4 : 5,
                    type == TowerType.WALL ? 3 : 5);
            assertThat(gameService.getGameState(gameId, ownerId).toursDisponibles()).doesNotContain(type);
            assertThatThrownBy(() -> gameService.placeTower(pose)).isInstanceOf(TowerNotUnlockedException.class);
            game().completeWave(100, OffsetDateTime.now());
            assertThat(gameService.getGameState(gameId, ownerId).toursDisponibles()).contains(type);
            assertThat(gameService.placeTower(pose).getType()).isEqualTo(type);
        }
    }

    @Test
    @DisplayName("Dix préparations à Solkar sans palier, démon de givre ni boss")
    void preparationsSolkar() {
        gameId = gameService.createGame(ownerId, "Solkar", "desert", Game.ModePartie.HISTOIRE);
        for (int vague = 1; vague <= 10; vague++) {
            var apercu = gameService.getNextWavePreview(gameId, ownerId);
            assertThat(apercu.enemyTypes()).doesNotContain(EnemyType.CHARIOT,
                    EnemyType.BOSS_WARLORD);
            game().completeWave(0, OffsetDateTime.now());
            assertThat(game().availableBonuses()).isEmpty();
        }
    }

    @Test
    @DisplayName("La défense de Solkar continue après la première vague")
    void plusieursVaguesSolkar() {
        gameId = gameService.createGame(ownerId, "Solkar", "desert", Game.ModePartie.HISTOIRE);
        gameService.jouerMission(gameId, ownerId, Ordre.DEPLOYER, "zahir");
        assertThat(game().getEndedAt()).isNull();
        assertThat(game().getWaveNumber()).isOne();
    }

    @Test
    @DisplayName("Dix ordres distincts terminent Solkar sans bonus ni record de Survie")
    void tenirDixVagues() {
        var carte = MapCatalog.buildMap("desert");
        gameId = games.create(new NewGame(ownerId, "Solkar", "desert", 6L, Game.STARTING_GOLD,
                carte, Game.ModePartie.HISTOIRE)).getId();
        // Isoler la condition de victoire de la stratégie d’achat.
        for (var position : pathfinding.buildableCells(carte)) {
            var tour = new Tower(TowerType.ARCHER, position.x(), position.y());
            tour.upgrade();
            carte.placeTower(tour);
        }
        List<String> dialogues = new java.util.ArrayList<>();
        for (int numero = 1; numero <= 10; numero++) {
            var bilan = gameService.jouerMission(gameId, ownerId, Ordre.RESTER_AU_PALAIS, "zahir", numero);
            assertThat(bilan.partie().waveNumber()).isEqualTo(numero);
            assertThat(bilan.partie().status()).isEqualTo(numero == 10 ? "MISSION_ACCOMPLIE" : "IN_PROGRESS");
            assertThat(bilan.partie().awaitingBonusChoice()).isFalse();
            assertThat(bilan.partie().recrue().xp()).isZero();
            bilan.dialogues().forEach(ligne -> dialogues.add(ligne.id()));
        }
        assertThat(dialogues).doesNotHaveDuplicates().containsSubsequence("bilan_1", "bilan_3", "bilan_5",
                "bilan_7", "bilan_9", "bilan_10").contains("sapeur", "chevalier").doesNotContain("defaite");
        assertThat(gameService.reprendreSolkar(ownerId)).hasValueSatisfying(fin -> {
            assertThat(fin.status()).isEqualTo("MISSION_ACCOMPLIE");
            assertThat(fin.waveNumber()).isEqualTo(10);
            assertThat(fin.dernierBilan()).containsExactly("bilan_10");
        });
        assertThat(players.findById(ownerId).orElseThrow().bestWave()).isZero();
        assertThat(players.mapScores().find(ownerId, "desert")).isEmpty();
    }
}
