package com.kcdformes.domain.service;

import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.WaveSimulationService.ResultatVagueCampagne;

import java.util.ArrayList;
import java.util.List;

/** Le serveur choisit les interventions sur le journal réel. Les textes restent dans Godot. */
public final class DialoguesSolkar {
    /** Le tick zéro précède le rejeu, les scènes de bilan n’ont pas de tick. */
    public record Intervention(String id, Integer tick) {}

    private final Game partie;
    private final List<Intervention> interventions = new ArrayList<>();

    public DialoguesSolkar(Game partie) {
        this.partie = partie;
    }

    public List<Intervention> composer(GameMap carte, ProfilHeros profil, Ordre ordre, ResultatVagueCampagne resultat) {
        Recrue avant = partie.getRecrue();
        if (avant.indisponibilite() == 0) {
            String situation = ordre == Ordre.DEPLOYER ? "sortie_" : "palais_";
            if (ordre == Ordre.DEPLOYER && avant.pv() * 3 < profil.pvMax()) {
                situation = "risque_";
            }
            proposer(situation + profil.id(), 0);
        }
        for (var instant : resultat.vague().ticks()) {
            int tick = instant.tick();
            for (var ennemi : instant.enemies()) {
                switch (ennemi.enemyType()) {
                    case "SAPEUR" -> proposer("sapeur", tick);
                    case "DARK_KNIGHT" -> proposer("chevalier", tick);
                }
            }
            if (!instant.destroyedTowers().isEmpty()) {
                proposer("tour_perdue", tick);
            }
            if (instant.castleHp() < Castle.MAX_HP) {
                proposer("palais_touche", tick);
            }
            if (instant.castleHp() * 3 < Castle.MAX_HP) {
                proposer("palais_critique", tick);
            }
        }
        if (profil == ProfilHeros.NAYLA) {
            // Le dernier virage de Solkar en remontant la route débouche sur la ligne de la brèche.
            var virage = carte.getWaypoints().get(1);
            resultat.heros().stream().filter(h -> h.pv() > 0 && h.y() == virage.y() && h.x() < virage.x())
                    .findFirst().ifPresent(h -> proposer("virage", h.tick()));
        }
        if (partie.getCastle().isDestroyed()) {
            proposer("defaite", null);
        } else {
            if (avant.pv() > 0 && resultat.recrue().pv() == 0) {
                proposer("chute_" + profil.id(), null);
            } else if (avant.pv() == 0 && resultat.recrue().pv() > 0) {
                proposer("retour_" + profil.id(), null);
            }
            int vague = partie.nextWaveNumber();
            boolean naylaBlessee = profil == ProfilHeros.NAYLA && resultat.recrue().pv() == 0;
            switch (vague) {
                case 1, 3, 7, 10 -> proposer("bilan_" + vague, null);
                case 5, 9 -> proposer("bilan_" + vague + (naylaBlessee ? "_garde" : ""), null);
            }
        }
        return List.copyOf(interventions);
    }

    private void proposer(String id, Integer tick) {
        if (partie.premiereReplique(id)) {
            interventions.add(new Intervention(id, tick));
        }
    }
}
