package com.kcdformes.domain.port.in.query;

import com.kcdformes.domain.model.SeuilSolkar;
import com.kcdformes.domain.model.BonusType;
import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Game.ModePartie;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.MembreSolkar.Grade;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.model.TowerType;
import com.kcdformes.domain.service.CombatHeros.TickHeros;
import com.kcdformes.domain.service.CombatHeros.Ordre;

import java.util.List;
import java.util.UUID;

public interface GetGameStateUseCase {

    // awaitingBonusChoice : permet au frontend de re-proposer le choix de bonus
    // après un rechargement de page survenu pendant qu'un palier était en attente
    // (voir Game.requireNoPendingBonus / ChooseBonusUseCase).
    // availableBonuses : les options à proposer dans ce cas — sans elles, un
    // rechargement pendant un palier rouvrait une modale de choix VIDE (la liste
    // n'arrivait auparavant que dans la réponse de vague), bloquant la partie.
    record FicheHeros(String heros, int pv, int pvMax, int xp, int indisponibilite, Grade grade, Integer xpProchainGrade, int degats, int riposte, Double progression,
                      TickHeros position, Ordre ordre, List<Ordre> ordresPossibles) {}

    record GameStateResult(UUID gameId, UUID castleId, GameMap map, int waveNumber, int gold, String status,
                            ModePartie mode, Difficulte difficulte, Recrue recrue, TickHeros positionHeros, List<String> dernierBilan, List<FicheHeros> escouade,
                            SeuilSolkar.Vue seuil,
                            List<TowerType> toursDisponibles, int castleHp, int castleMaxHp, boolean awaitingBonusChoice,
                            List<BonusType> availableBonuses) {}

    // playerId : identité du joueur authentifié — l'état d'une partie n'est visible
    // que par son propriétaire (voir GameService.loadOwnedGame).
    GameStateResult getGameState(UUID gameId, UUID playerId);
}
