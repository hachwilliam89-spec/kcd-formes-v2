package com.kcdformes.application.usecase;

import com.kcdformes.domain.model.BonusType;
import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.Position;
import com.kcdformes.domain.model.Tower;
import com.kcdformes.domain.model.TowerType;
import com.kcdformes.domain.model.match.Match;
import com.kcdformes.domain.model.match.MatchCommand;
import com.kcdformes.domain.model.match.MatchGameState;
import com.kcdformes.domain.model.match.MatchMode;
import com.kcdformes.domain.model.match.MatchPlayer;
import com.kcdformes.domain.model.match.SendCatalog;
import com.kcdformes.domain.port.out.MatchBroadcaster;
import com.kcdformes.domain.service.PathfindingService;
import com.kcdformes.domain.service.PlaceTowerService;
import org.springframework.stereotype.Service;

/**
 * Valide et applique les actions des joueurs mises en file (voir Match.submit).
 * Appelé uniquement par la boucle de tick, au début de chaque tick : un plateau
 * n'est donc jamais modifié pendant que le moteur le parcourt.
 */
@Service
public class MatchCommandService {

    // Or de base du bonus GOLD_INJECTION, multiplié par la vague (comme le solo).
    private static final int GOLD_INJECTION_PER_WAVE = 40;

    private final MatchBroadcaster broadcaster;
    private final PathfindingService pathfindingService;

    public MatchCommandService(MatchBroadcaster broadcaster, PathfindingService pathfindingService) {
        this.broadcaster = broadcaster;
        this.pathfindingService = pathfindingService;
    }

    /** Applique les actions en attente, dans l'ordre reçu. Un refus est signalé à
     *  son auteur et n'empêche pas les actions suivantes. */
    public void applyPending(Match match) {
        for (MatchCommand command : match.drainCommands()) {
            try {
                apply(match, command);
            } catch (IllegalArgumentException | IllegalStateException refusal) {
                broadcaster.sendError(command.playerId(), refusal.getMessage());
            }
        }
    }

    private void apply(Match match, MatchCommand command) {
        switch (command) {
            case MatchCommand.PlaceTower placement -> placeTower(match, placement);
            case MatchCommand.SendCreep creep -> sendCreep(match, creep);
            case MatchCommand.ChooseBonus bonus -> chooseBonus(match, bonus);
        }
    }

    /** Pose une tour : case constructible et or suffisant, puis or débité. En coop l'or
     *  est partagé (plateau commun) ; en versus chaque joueur agit sur SON plateau. */
    private void placeTower(Match match, MatchCommand.PlaceTower placement) {
        MatchGameState board = boardOf(match, placement);
        GameMap map = board.map;

        int x = placement.x();
        int y = placement.y();
        TowerType type;
        try {
            type = TowerType.valueOf(placement.towerType());
        } catch (IllegalArgumentException e) {
            throw new IllegalArgumentException("Type de tour inconnu : " + placement.towerType());
        }
        if (!map.isValidPosition(x, y)) {
            throw new IllegalArgumentException("Position hors de la carte");
        }
        Position cell = new Position(x, y);
        boolean onCorridor = pathfindingService.corridorCells(map).contains(cell);
        if (type == TowerType.WALL) {
            if (!onCorridor) throw new IllegalStateException("Le mur se pose sur le couloir des ennemis");
            long walls = map.getTowers().stream().filter(t -> t.getType() == TowerType.WALL).count();
            if (walls >= PlaceTowerService.MAX_WALLS) {
                throw new IllegalStateException("Limite de murs atteinte (" + PlaceTowerService.MAX_WALLS + ")");
            }
        } else if (onCorridor) {
            throw new IllegalStateException("Impossible de construire sur le couloir des ennemis");
        } else if (!pathfindingService.buildableCells(map).contains(cell)) {
            throw new IllegalStateException("Zone de décor : construis en bordure de route");
        }
        if (map.getTowerAt(x, y).isPresent()) {
            throw new IllegalStateException("Case déjà occupée");
        }
        if (type.baseCost > board.gold) {
            throw new IllegalStateException("Or insuffisant");
        }
        board.gold -= type.baseCost;
        map.placeTower(new Tower(type, x, y));
    }

    /** Envoi versus (rush) : dépense de l'or pour lâcher un ennemi chez l'adversaire.
     *  L'or investi augmente le revenu passif de l'envoyeur (payé en fin de vague),
     *  pour récompenser l'agression. */
    private void sendCreep(Match match, MatchCommand.SendCreep creep) {
        if (match.getMode() != MatchMode.VERSUS) {
            throw new IllegalStateException("Envoi possible uniquement en versus");
        }
        MatchGameState mine = match.getPlayerState(creep.playerId());
        MatchPlayer opponent = match.opponentOf(creep.playerId())
                .orElseThrow(() -> new IllegalStateException("Pas d'adversaire"));
        MatchGameState theirs = match.getPlayerState(opponent.getPlayerId());
        if (mine == null || theirs == null) throw new IllegalStateException("Partie non initialisée");

        EnemyType type;
        try {
            type = EnemyType.valueOf(creep.enemyType());
        } catch (IllegalArgumentException e) {
            throw new IllegalArgumentException("Type d'ennemi inconnu : " + creep.enemyType());
        }
        int cost = SendCatalog.cost(type);
        if (cost <= 0) throw new IllegalArgumentException("Cet ennemi ne peut pas être envoyé");
        if (cost > mine.gold) throw new IllegalStateException("Or insuffisant");

        mine.gold -= cost;
        mine.income += SendCatalog.income(type); // revenu passif accru
        theirs.incomingSends.add(type);          // débarque chez l'adversaire
    }

    /** Applique un bonus gagné au nombre de kills, avec les mêmes effets qu'en solo. */
    private void chooseBonus(Match match, MatchCommand.ChooseBonus bonus) {
        MatchGameState board = boardOf(match, bonus);
        if (board.pendingBonuses <= 0) throw new IllegalStateException("Aucun bonus disponible");

        BonusType type;
        try {
            type = BonusType.valueOf(bonus.bonusType());
        } catch (IllegalArgumentException e) {
            throw new IllegalArgumentException("Bonus inconnu : " + bonus.bonusType());
        }
        switch (type) {
            case GOLD_INJECTION -> board.gold += board.wave * GOLD_INJECTION_PER_WAVE;
            case CASTLE_REPAIR -> board.castleHp = board.castleMaxHp;
            case TOWER_REPAIR -> board.map.getTowers().forEach(t -> t.repair());
        }
        board.pendingBonuses--;
    }

    /** Plateau du joueur en versus, plateau partagé en coop. */
    private MatchGameState boardOf(Match match, MatchCommand command) {
        return match.getMode() == MatchMode.VERSUS
                ? match.getPlayerState(command.playerId())
                : match.getGameState();
    }
}
