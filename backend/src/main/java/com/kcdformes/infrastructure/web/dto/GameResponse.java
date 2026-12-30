package com.kcdformes.infrastructure.web.dto;

import com.kcdformes.domain.model.SeuilSolkar;
import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.model.TowerType;
import com.kcdformes.domain.port.in.query.GetGameStateUseCase.GameStateResult;
import com.kcdformes.domain.service.CombatHeros.TickHeros;

import com.kcdformes.domain.port.in.query.GetGameStateUseCase.FicheHeros;
import java.util.List;
import java.util.UUID;

public record GameResponse(
        UUID gameId,
        UUID castleId,
        String status,
        String mode,
        Difficulte difficulte,
        Recrue recrue,
        TickHeros positionHeros,
        List<String> dernierBilan,
        List<FicheHeros> escouade,
        SeuilSolkar.Vue seuil,
        List<TowerType> toursDisponibles,
        int waveNumber,
        int gold,
        int castleHp,
        int castleMaxHp,
        MapResponse map,
        // Permet au frontend de re-proposer le choix de bonus après un rechargement
        // de page survenu pendant qu'un palier était en attente (voir BonusType).
        // availableBonuses accompagne le flag : sans les options, la modale de
        // choix rouvrait VIDE après un F5 pendant un palier et bloquait la partie.
        boolean awaitingBonusChoice,
        List<BonusOptionResponse> availableBonuses
) {
    public record MapResponse(
            int width,
            int height,
            List<TowerResponse> towers
    ) {}

    public static GameResponse from(GameStateResult state) {
        List<TowerResponse> towers = state.map().getTowers().stream()
                .map(TowerResponse::from)
                .toList();

        return new GameResponse(
                state.gameId(), state.castleId(), state.status(), state.mode().name(),
                state.difficulte(), state.recrue(), state.positionHeros(), state.dernierBilan(), state.escouade(), state.seuil(),
                state.toursDisponibles(), state.waveNumber(),
                state.gold(), state.castleHp(), state.castleMaxHp(),
                new MapResponse(state.map().getWidth(), state.map().getHeight(), towers),
                state.awaitingBonusChoice(),
                state.availableBonuses().stream().map(BonusOptionResponse::from).toList()
        );
    }
}
