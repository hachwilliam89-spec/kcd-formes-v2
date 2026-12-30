package com.kcdformes.infrastructure.web.controller;

import com.kcdformes.domain.port.in.command.JouerMissionUseCase;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.DialoguesSolkar.Intervention;
import com.kcdformes.domain.service.CombatHeros.TickHeros;
import com.kcdformes.infrastructure.web.dto.GameResponse;
import com.kcdformes.infrastructure.web.dto.WaveResponse;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/games/{gameId}/campagne")
public class MissionController {
    private final JouerMissionUseCase missions;

    public MissionController(JouerMissionUseCase missions) {
        this.missions = missions;
    }

    public record Commande(@NotNull Ordre ordre, String heros, Integer vague) {}
    public record Reponse(WaveResponse vague, List<TickHeros> heros, GameResponse partie, List<Intervention> dialogues) {}

    @PostMapping("/mission")
    public Reponse jouer(@PathVariable UUID gameId, Authentication auth, @Valid @RequestBody Commande commande) {
        var resultat = missions.jouerMission(gameId, UUID.fromString(auth.getName()), commande.ordre(),
                commande.heros(), commande.vague() == null ? 1 : commande.vague());
        return new Reponse(WaveResponse.from(resultat.vague()), resultat.heros(), GameResponse.from(resultat.partie()),
                resultat.dialogues());
    }
}
