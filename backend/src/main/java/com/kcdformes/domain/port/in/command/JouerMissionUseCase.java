package com.kcdformes.domain.port.in.command;

import com.kcdformes.domain.port.in.command.StartWaveUseCase.StartWaveResult;
import com.kcdformes.domain.port.in.query.GetGameStateUseCase.GameStateResult;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.DragonSolaire;
import com.kcdformes.domain.service.DialoguesSolkar.Intervention;
import com.kcdformes.domain.service.CombatHeros.TickHeros;

import java.util.List;
import java.util.UUID;
import java.util.Map;

public interface JouerMissionUseCase {
    record ResultatMission(StartWaveResult vague, List<TickHeros> heros, GameStateResult partie, List<Intervention> dialogues,
                           List<DragonSolaire.Evenement> dragon) {}

    ResultatMission jouerEscouade(UUID partie, UUID joueur, Map<String, Ordre> ordres, int vague);

    default ResultatMission jouerMission(UUID partie, UUID joueur, Ordre ordre) {
        return jouerMission(partie, joueur, ordre, null);
    }

    default ResultatMission jouerMission(UUID partie, UUID joueur, Ordre ordre, String heros) {
        return jouerMission(partie, joueur, ordre, heros, 1);
    }

    ResultatMission jouerMission(UUID partie, UUID joueur, Ordre ordre, String heros, int vague);
}
