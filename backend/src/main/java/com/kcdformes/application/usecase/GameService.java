package com.kcdformes.application.usecase;

import com.kcdformes.domain.exception.TowerNotUnlockedException;
import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Game.ModePartie;
import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.GameStatus;
import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.model.Position;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.model.SeasonalTerrain;
import com.kcdformes.domain.model.Tower;
import com.kcdformes.domain.model.Wave;
import com.kcdformes.domain.model.WavePreview;
import com.kcdformes.domain.port.in.command.ChooseBonusUseCase;
import com.kcdformes.domain.port.in.command.JouerMissionUseCase;
import com.kcdformes.domain.port.in.command.PlaceTowerUseCase;
import com.kcdformes.domain.port.in.command.SetTargetingModeUseCase;
import com.kcdformes.domain.port.in.command.StartWaveUseCase;
import com.kcdformes.domain.port.in.command.UpgradeTowerUseCase;
import com.kcdformes.domain.port.in.query.GetGameStateUseCase;
import com.kcdformes.domain.port.in.query.GetWavePreviewUseCase;
import com.kcdformes.domain.port.out.GameRepository.NewGame;
import com.kcdformes.domain.port.out.GameRepository;
import com.kcdformes.domain.port.out.MapScoreRepository.MapScore;
import com.kcdformes.domain.port.out.MapScoreRepository;
import com.kcdformes.domain.port.out.PlayerRepository.PlayerData;
import com.kcdformes.domain.port.out.PlayerRepository;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.CombatHeros;
import com.kcdformes.domain.service.DialoguesSolkar;
import com.kcdformes.domain.service.PathfindingService;
import com.kcdformes.domain.service.PlaceTowerService;
import com.kcdformes.domain.service.UpgradeTowerService;
import com.kcdformes.domain.service.WaveFactory;
import com.kcdformes.domain.service.WaveSimulationService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;

/**
 * Orchestration des parties solo : charge la partie, délègue les règles au domaine
 * (Game, PlaceTowerService, WaveSimulationService…) et enregistre le résultat.
 */
@Service
public class GameService implements JouerMissionUseCase, PlaceTowerUseCase, StartWaveUseCase, GetGameStateUseCase,
        GetWavePreviewUseCase, UpgradeTowerUseCase, ChooseBonusUseCase, SetTargetingModeUseCase {

    private final GameRepository gameRepository;
    private final PlayerRepository playerRepository;
    private final MapScoreRepository mapScoreRepository;
    private final PathfindingService pathfindingService;
    private final WaveFactory waveFactory;
    private final WaveSimulationService waveSimulationService;

    public GameService(GameRepository gameRepository,
                       PlayerRepository playerRepository,
                       MapScoreRepository mapScoreRepository,
                       PathfindingService pathfindingService,
                       WaveFactory waveFactory,
                       WaveSimulationService waveSimulationService) {
        this.gameRepository = gameRepository;
        this.playerRepository = playerRepository;
        this.mapScoreRepository = mapScoreRepository;
        this.pathfindingService = pathfindingService;
        this.waveFactory = waveFactory;
        this.waveSimulationService = waveSimulationService;
    }

    /** Crée une partie sur la carte choisie (désert par défaut). @return l'id de la partie. */
    @Transactional
    public UUID createGame(UUID playerId, String castleName, String mapId) {
        return createGame(playerId, castleName, mapId, ModePartie.SURVIE);
    }

    @Transactional
    public UUID createGame(UUID playerId, String castleName, String mapId, ModePartie mode) {
        return createGame(playerId, castleName, mapId, mode, null);
    }

    @Transactional
    public UUID createGame(UUID playerId, String castleName, String mapId, ModePartie mode, String heros) {
        return createGame(playerId, castleName, mapId, mode, heros, null);
    }

    @Transactional
    public UUID createGame(UUID playerId, String castleName, String mapId, ModePartie mode, String heros,
                           Difficulte difficulte) {
        requirePlayer(playerId);
        String carte = MapCatalog.normalize(mapId);
        ModePartie modePartie = mode == null ? ModePartie.SURVIE : mode;
        modePartie.verifierCarte(carte);
        Game game = gameRepository.create(new NewGame(
                playerId,
                castleName,
                carte,
                ThreadLocalRandom.current().nextLong(),
                Game.STARTING_GOLD,
                MapCatalog.buildMap(carte),
                modePartie));
        if (heros != null) {
            game.choisirRecrue(heros);
        }
        if (difficulte != null) {
            game.choisirDifficulte(difficulte);
        }
        if (heros != null || difficulte != null) {
            gameRepository.save(game);
        }
        return game.getId();
    }

    @Override
    @Transactional
    public Tower placeTower(PlaceTowerCommand command) {
        Game game = loadOwnedGame(command.gameId(), command.playerId());
        game.requireInProgress();
        int record = recordSurvie(game);
        if (!game.toursDisponibles(record).contains(command.towerType())) {
            throw new TowerNotUnlockedException(command.towerType(), game.progressionTours(record));
        }

        int cost = command.towerType().baseCost;
        game.requireGold(cost);
        Tower tower = new PlaceTowerService(gameRepository, pathfindingService).placeTower(command);

        // Débit après la pose : un emplacement refusé ne coûte rien.
        game.spendGold(cost);
        gameRepository.save(game);
        return tower;
    }

    @Override
    @Transactional
    public Tower upgradeTower(UpgradeTowerCommand command) {
        Game game = loadOwnedGame(command.gameId(), command.playerId());
        game.requireInProgress();

        Tower existing = requireTower(requireMap(command.gameId()), command.towerId());
        if (existing.isMaxLevel()) {
            throw new IllegalArgumentException("Tower already at max level: " + command.towerId());
        }

        // Coût lu avant l'amélioration : il dépend du niveau courant (voir Tower.getUpgradeCost).
        game.spendGold(existing.getUpgradeCost());
        Tower tower = new UpgradeTowerService(gameRepository).upgradeTower(command);
        gameRepository.save(game);
        return tower;
    }

    // Gratuit et réversible à volonté hors combat : le mode de ciblage est un réglage
    // tactique, le rendre payant découragerait l'expérimentation.
    @Override
    @Transactional
    public Tower setTargetingMode(SetTargetingModeCommand command) {
        Game game = loadOwnedGame(command.gameId(), command.playerId());
        game.requireInProgress();

        GameMap map = requireMap(command.gameId());
        Tower tower = requireTower(map, command.towerId());
        tower.setTargetingMode(command.mode());
        gameRepository.saveMap(command.gameId(), map);
        return tower;
    }

    @Override
    @Transactional
    public StartWaveResult startWave(StartWaveCommand command) {
        Game game = loadOwnedGame(command.gameId(), command.playerId());
        game.verifierVagueSurvie();

        GameMap map = requireMap(command.gameId());
        Wave wave = preparerVague(game, map);
        var result = waveSimulationService.simulate(map, wave, game.getCastle());
        game.completeWave(result.goldEarned(), OffsetDateTime.now());
        enregistrerVague(game, map);
        recordBestWave(game);
        return bilan(game, wave, result);
    }

    @Override
    @Transactional
    public ResultatMission jouerMission(UUID partie, UUID joueur, Ordre ordre, String heros, int vague) {
        Game game = loadOwnedGame(partie, joueur);
        if (ordre == Ordre.TENIR) {
            throw new IllegalArgumentException("Tenir exige des ordres individuels");
        }
        ProfilHeros profil = game.preparerMission(heros, vague, ordre == Ordre.DEPLOYER);
        GameMap map = requireMap(partie);
        Wave wave = preparerVague(game, map);
        var resultat = waveSimulationService.simulerCampagne(map, wave, game.getCastle(), profil, ordre,
                game.getRecrue(), game.getDifficulte());
        var dialogues = new DialoguesSolkar(game).composer(map, profil, ordre, resultat);
        game.terminerVagueMission(resultat.vague().goldEarned(), OffsetDateTime.now(), resultat.recrue());
        enregistrerVague(game, map);
        return new ResultatMission(bilan(game, wave, resultat.vague()), resultat.heros(), etatPartie(game, map), dialogues, List.of());
    }

    @Override
    @Transactional
    public ResultatMission jouerEscouade(UUID partie, UUID joueur, Map<String, Ordre> ordres, int vague) {
        Game game = loadOwnedGame(partie, joueur);
        var membres = game.preparerEscouade(ordres, vague);
        GameMap carte = requireMap(partie);
        Wave assaut = preparerVague(game, carte);
        var resultat = waveSimulationService.simulerEscouade(carte, assaut, game.getCastle(), membres, game.getDifficulte(), game.getSeuil());
        var dialogues = new DialoguesSolkar(game).composer(carte, membres, resultat);
        game.terminerEscouade(resultat.vague().goldEarned(), OffsetDateTime.now(), resultat.membres(), resultat.seuil());
        enregistrerVague(game, carte);
        return new ResultatMission(bilan(game, assaut, resultat.vague()), resultat.heros(), etatPartie(game, carte), dialogues, resultat.dragon());
    }

    private Wave preparerVague(Game game, GameMap map) {
        List<Position> departs = map.getLanes().stream().map(List::getFirst).toList();
        Wave wave = waveFactory.createWave(game.nextWaveNumber(), departs, game.getSeed(), game.getMode(),
                game.getDifficulte());
        wave.start();
        return wave;
    }

    private void enregistrerVague(Game game, GameMap map) {
        // La simulation peut aussi endommager ou détruire des tours.
        gameRepository.saveMap(game.getId(), map);
        gameRepository.save(game);
    }

    private StartWaveResult bilan(Game game, Wave wave, WaveSimulationService.SimulationResult result) {
        Castle castle = game.getCastle();
        return new StartWaveResult(
                wave,
                result.ticks(),
                result.goldEarned(),
                castle.getHp(),
                castle.getMaxHp(),
                result.castleDamageTaken(),
                castle.isDestroyed(),
                game.getStatus().name(),
                game.isAwaitingBonusChoice(),
                game.availableBonuses()
        );
    }

    @Override
    @Transactional
    public ChooseBonusResult chooseBonus(ChooseBonusCommand command) {
        Game game = loadOwnedGame(command.gameId(), command.playerId());
        game.requireInProgress();

        GameMap map = requireMap(command.gameId());
        game.chooseBonus(command.bonusType(), map);
        gameRepository.saveMap(command.gameId(), map);
        gameRepository.save(game);

        Castle castle = game.getCastle();
        return new ChooseBonusResult(command.bonusType(), game.getGold(), castle.getHp(), castle.getMaxHp());
    }

    // Même numéro et même seed que startWave : l'aperçu décrit exactement la vague
    // qui sera jouée.
    @Override
    @Transactional(readOnly = true)
    public WavePreview getNextWavePreview(UUID gameId, UUID playerId) {
        Game game = loadOwnedGame(gameId, playerId);
        WavePreview preview = waveFactory.previewWave(game.nextWaveNumber(), game.getSeed(), game.getMode());
        return new WavePreview(preview.waveNumber(), preview.enemyTypes(), preview.newEnemyTypes(), preview.bossWave(),
                SeasonalTerrain.forecast(MapCatalog.terrain(game.getMapId()), preview.waveNumber()));
    }

    @Override
    @Transactional(readOnly = true)
    public GameStateResult getGameState(UUID gameId, UUID playerId) {
        Game game = loadOwnedGame(gameId, playerId);
        return etatPartie(game, requireMap(gameId));
    }

    @Transactional(readOnly = true)
    public Optional<GameStateResult> reprendreSolkar(UUID joueur) {
        return gameRepository.derniereMission(joueur)
                .filter(game -> game.getStatus() == GameStatus.IN_PROGRESS || !game.getDernierBilan().isEmpty())
                .map(game -> etatPartie(game, requireMap(game.getId())));
    }

    private GameStateResult etatPartie(Game game, GameMap map) {
        Castle castle = game.getCastle();
        CombatHeros.TickHeros position = null;
        if (game.getRecrue() != null && game.getRecrue().progression() != null) {
            position = CombatHeros.positionReprise(game.profilRecrue(),
                    pathfindingService.findLanePaths(map).getFirst(), game.getRecrue());
        }
        var effectif = game.effectif();
        List<Position> voie = effectif.isEmpty() ? List.of() : pathfindingService.findLanePaths(map).getFirst();
        var fiches = effectif.stream().map(membre -> {
            var etat = membre.etat();
            var lieu = etat.progression() == null ? null : CombatHeros.positionReprise(membre.profil(), voie, etat);
            return new FicheHeros(etat.heros(), etat.pv(), membre.profil().pvMax(), etat.xp(), etat.indisponibilite(),
                    membre.grade(), membre.xpProchainGrade(), membre.degats(), membre.riposte(), etat.progression(), lieu, membre.ordre(), membre.ordresPossibles());
        }).toList();
        return new GameStateResult(
                game.getId(),
                castle.getId(),
                map,
                game.getWaveNumber(),
                game.getGold(),
                game.getStatus().name(),
                game.getMode(), game.getDifficulte(), game.getRecrue(), position, game.getDernierBilan(), fiches,
                game.getMode() == ModePartie.HISTOIRE ? game.getSeuil().vue(map.getPathStart()) : null,
                game.toursDisponibles(recordSurvie(game)),
                castle.getHp(),
                castle.getMaxHp(),
                game.isAwaitingBonusChoice(),
                game.availableBonuses()
        );
    }

    /**
     * Charge une partie en vérifiant qu'elle appartient bien au joueur authentifié.
     * Une partie qui existe mais appartient à un autre joueur est traitée exactement
     * comme une partie inexistante (même exception, même message) : répondre
     * différemment (ex. 403) confirmerait à un attaquant que l'UUID visé existe.
     * Sans cette vérification, n'importe quel joueur connecté pouvait jouer, lire
     * ou saboter la partie d'un autre en connaissant son UUID (IDOR).
     */
    private Game loadOwnedGame(UUID gameId, UUID playerId) {
        return gameRepository.findById(gameId)
                .filter(game -> game.belongsTo(playerId))
                .orElseThrow(() -> new IllegalArgumentException("Game not found: " + gameId));
    }

    private PlayerData requirePlayer(UUID playerId) {
        return playerRepository.findById(playerId)
                .orElseThrow(() -> new IllegalArgumentException("Player not found: " + playerId));
    }

    private GameMap requireMap(UUID gameId) {
        return gameRepository.findMapByGameId(gameId)
                .orElseThrow(() -> new IllegalArgumentException("Map not found for game: " + gameId));
    }

    private static Tower requireTower(GameMap map, UUID towerId) {
        return map.getTowerById(towerId)
                .orElseThrow(() -> new IllegalArgumentException("Tower not found: " + towerId));
    }

    private int recordSurvie(Game game) {
        return game.getMode() == ModePartie.SURVIE ? requirePlayer(game.getPlayerId()).bestWave() : 0;
    }

    /**
     * Met à jour la meilleure vague du compte et celle de la carte jouée. À chaque
     * vague, pas seulement à la défaite : un déblocage sert dès la partie en cours.
     */
    private void recordBestWave(Game game) {
        UUID playerId = game.getPlayerId();
        int reachedWave = game.getWaveNumber();
        if (reachedWave > requirePlayer(playerId).bestWave()) {
            playerRepository.updateBestWave(playerId, reachedWave);
        }
        int bestOnMap = mapScoreRepository.find(playerId, game.getMapId()).map(MapScore::bestWave).orElse(0);
        if (reachedWave > bestOnMap) {
            mapScoreRepository.save(playerId, game.getMapId(), reachedWave);
        }
    }
}
