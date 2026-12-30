package com.kcdformes.infrastructure.persistence.repository;

import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.SeuilSolkar;
import com.kcdformes.domain.model.Game.ModePartie;
import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.GameStatus;
import com.kcdformes.domain.port.out.GameRepository;
import com.kcdformes.infrastructure.persistence.entity.CastleEntity;
import com.kcdformes.infrastructure.persistence.entity.GameEntity;
import com.kcdformes.infrastructure.persistence.entity.PlayerEntity;
import com.kcdformes.infrastructure.persistence.mapper.GameMapMapper;
import org.springframework.stereotype.Component;

import java.util.Optional;
import java.util.UUID;

/**
 * Adapte le port GameRepository à JPA. Une partie occupe deux tables : games
 * (progression) et castles (PV du château et carte en jsonb).
 *
 * À appeler dans la transaction du use case : save() y retrouve l'entité déjà
 * chargée, donc sa version d'origine, et le verrou optimiste (GameEntity.version)
 * refuse bien une seconde requête concurrente.
 */
@Component
public class GameRepositoryAdapter implements GameRepository {

    private final GameJpaRepository gameJpaRepository;
    private final CastleJpaRepository castleJpaRepository;
    private final PlayerJpaRepository playerJpaRepository;
    private final GameMapMapper gameMapMapper;

    public GameRepositoryAdapter(GameJpaRepository gameJpaRepository,
                                 CastleJpaRepository castleJpaRepository,
                                 PlayerJpaRepository playerJpaRepository,
                                 GameMapMapper gameMapMapper) {
        this.gameJpaRepository = gameJpaRepository;
        this.castleJpaRepository = castleJpaRepository;
        this.playerJpaRepository = playerJpaRepository;
        this.gameMapMapper = gameMapMapper;
    }

    @Override
    public Game create(NewGame newGame) {
        PlayerEntity player = playerJpaRepository.getReferenceById(newGame.playerId());

        CastleEntity castle = new CastleEntity();
        castle.setPlayer(player);
        castle.setName(newGame.castleName());
        castle.setMapState(gameMapMapper.toJson(newGame.map()));

        GameEntity game = new GameEntity();
        game.setPlayer(player);
        game.setCastle(castleJpaRepository.save(castle));
        game.setStatus(GameStatus.IN_PROGRESS.name());
        game.setMapId(newGame.mapId());
        game.setMode(newGame.mode().name());
        if (newGame.mode() == ModePartie.HISTOIRE) {
            game.setDifficulte(Difficulte.NORMAL);
        }
        game.setGold(newGame.gold());
        game.setSeed(newGame.seed());
        return toDomain(gameJpaRepository.save(game));
    }

    @Override
    public Optional<Game> derniereMission(UUID joueur) {
        return gameJpaRepository.findFirstByPlayerIdAndModeOrderByStartedAtDesc(joueur, ModePartie.HISTOIRE.name())
                .map(this::toDomain);
    }

    @Override
    public Optional<Game> findById(UUID gameId) {
        return gameJpaRepository.findById(gameId).map(this::toDomain);
    }

    @Override
    public void save(Game game) {
        GameEntity entity = requireEntity(game.getId());
        entity.setStatus(game.getStatus().name());
        entity.setMode(game.getMode().name());
        entity.setDifficulte(game.getDifficulte());
        entity.setRecrue(game.getRecrue());
        entity.setEscouade(game.getEscouade());
        entity.setFrappesSeuil(game.getSeuil().frappes());
        entity.setRepliques(game.getRepliques());
        entity.setDernierBilan(game.getDernierBilan());
        entity.setWaveNumber(game.getWaveNumber());
        entity.setGold(game.getGold());
        entity.setGoldEarned(game.getGoldEarned());
        entity.setAwaitingBonusChoice(game.isAwaitingBonusChoice());
        entity.setEndedAt(game.getEndedAt());
        entity.getCastle().setHp(game.getCastle().getHp());
        castleJpaRepository.save(entity.getCastle());
        gameJpaRepository.save(entity);
    }

    @Override
    public Optional<GameMap> findMapByGameId(UUID gameId) {
        return gameJpaRepository.findById(gameId)
                .map(game -> gameMapMapper.fromJson(game.getCastle().getMapState()));
    }

    @Override
    public void saveMap(UUID gameId, GameMap map) {
        CastleEntity castle = requireEntity(gameId).getCastle();
        castle.setMapState(gameMapMapper.toJson(map));
        castleJpaRepository.save(castle);
    }

    private GameEntity requireEntity(UUID gameId) {
        return gameJpaRepository.findById(gameId)
                .orElseThrow(() -> new IllegalArgumentException("Game not found: " + gameId));
    }

    private Game toDomain(GameEntity entity) {
        UUID playerId = entity.getPlayer().getId();
        CastleEntity castle = entity.getCastle();
        return new Game(
                entity.getId(),
                playerId,
                new Castle(castle.getId(), playerId, castle.getName(), castle.getHp(), Castle.MAX_HP, castle.getLevel()),
                entity.getMapId(),
                entity.getSeed(),
                ModePartie.valueOf(entity.getMode()),
                new Game.Progress(GameStatus.valueOf(entity.getStatus()), entity.getWaveNumber(), entity.getGold(),
                        entity.getGoldEarned(), entity.isAwaitingBonusChoice(), entity.getEndedAt()),
                entity.getDifficulte(), entity.getRecrue(), entity.getRepliques(), entity.getDernierBilan(), entity.getEscouade(),
                new SeuilSolkar(entity.getFrappesSeuil()));
    }
}
