package com.kcdformes.domain.service;

import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.model.SeuilSolkar;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.WaveSimulationService.ResultatVagueCampagne;

import com.kcdformes.domain.model.MembreSolkar;
import com.kcdformes.domain.service.WaveSimulationService.ResultatEscouade;
import java.util.Map;
import java.util.HashMap;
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
        var membre = new MembreSolkar(partie.getRecrue(), ordre);
        return composer(carte, List.of(membre), new ResultatEscouade(resultat.vague(), resultat.heros(),
                List.of(membre.apresVague(resultat.recrue())), null, List.of()));
    }

    public List<Intervention> composer(GameMap carte, List<MembreSolkar> ordres, ResultatEscouade resultat) {
        var briseur = resultat.vague().ticks().stream().flatMap(t -> t.enemies().stream())
                .filter(e -> e.enemyType().equals(EnemyType.BRISEUR.name()))
                .map(WaveSimulationService.EnemySnapshot::enemyId).findFirst();
        boolean assaut = resultat.seuil() != null && briseur.isPresent();
        if (assaut) proposer("briseur", 0);
        Map<String, Integer> chutes = new HashMap<>();
        for (var membre : ordres) {
            Recrue avant = membre.etat();
            if (avant.indisponibilite() != 0) {
                chutes.put(avant.heros(), 0);
                continue;
            }
            // Une seule voix au départ, même si les trois héros sortent ensemble.
            if (interventions.isEmpty() && membre.ordre() != Ordre.TENIR) {
                boolean sortir = membre.ordre() == Ordre.DEPLOYER;
                String situation = sortir ? "sortie_" : "palais_";
                if (sortir && avant.pv() * 3 < membre.profil().pvMax()) {
                    situation = "risque_";
                }
                proposer(situation + avant.heros(), 0);
            }
        }
        for (var etat : resultat.heros()) {
            if (etat.pv() == 0) chutes.putIfAbsent(etat.heros(), etat.tick());
        }
        for (var instant : resultat.vague().ticks()) {
            int tick = instant.tick();
            boolean zahirDisponible = tick < chutes.getOrDefault("zahir", Integer.MAX_VALUE);
            boolean idrissDisponible = tick < chutes.getOrDefault("idriss", Integer.MAX_VALUE);
            for (var ennemi : instant.enemies()) {
                switch (ennemi.enemyType()) {
                    case "SAPEUR" -> {
                        if (zahirDisponible) proposer("sapeur", tick);
                    }
                    case "DARK_KNIGHT" -> {
                        if (idrissDisponible) proposer("chevalier", tick);
                    }
                }
            }
            if (assaut && zahirDisponible && instant.towerDamageEvents().stream()
                    .anyMatch(coup -> coup.trace().type() == EnemyType.BRISEUR)) {
                proposer("tour_briseur", tick);
            }
            if (zahirDisponible && !instant.destroyedTowers().isEmpty()) {
                proposer("tour_perdue", tick);
            }
            if (instant.castleHp() < Castle.MAX_HP) {
                proposer("palais_touche", tick);
            }
            if (instant.castleHp() * 3 < Castle.MAX_HP) {
                proposer("palais_critique", tick);
            }
        }
        var virage = carte.getWaypoints().get(1);
        resultat.heros().stream().filter(h -> h.heros().equals("nayla") && h.pv() > 0
                        && h.y() == virage.y() && h.x() < virage.x())
                .findFirst().ifPresent(h -> proposer("virage", h.tick()));
        if (partie.getCastle().isDestroyed()) {
            proposer("defaite", null);
        } else {
            for (int i = 0; i < ordres.size(); i++) {
                var avant = ordres.get(i).etat();
                var apres = resultat.membres().get(i).etat();
                if (avant.pv() > 0 && apres.pv() == 0) {
                    proposer("chute_" + avant.heros(), null);
                } else if (avant.pv() == 0 && apres.pv() > 0) {
                    proposer("retour_" + avant.heros(), null);
                }
            }
            int vague = partie.nextWaveNumber();
            if (vague == 3 && blesse(resultat, "idriss")) proposer("infirmerie_idriss", null);
            if (vague == 5 && blesse(resultat, "zahir")) proposer("civiere_zahir", null);
            boolean naylaBlessee = blesse(resultat, "nayla");
            for (var evenement : resultat.dragon()) {
                switch (evenement.phase()) {
                    case ALERTE -> proposer("dragon", evenement.tick());
                    case RUPTURE -> proposer("borne", evenement.tick());
                    default -> { }
                }
            }
            if (assaut) {
                proposer("sommation", null);
                var chevalier = briseur.orElseThrow();
                if (resultat.vague().ticks().stream().anyMatch(t -> t.deaths().contains(chevalier))) {
                    proposer("briseur_vaincu", null);
                } else if (resultat.vague().ticks().stream().noneMatch(t -> t.reachedCastle().contains(chevalier))) {
                    proposer("rappel_briseur", null);
                }
            }
            if (resultat.seuil() != null && resultat.seuil().ferme()) {
                proposer(assaut ? "fermeture_briseur" : "fermeture", null);
            } else if (resultat.seuil() != null && vague == SeuilSolkar.DERNIERE_VAGUE) {
                proposer("seuil_ouvert", null);
            } else switch (vague) {
                case 1, 3, 7, 10 -> proposer("bilan_" + vague, null);
                case 5, 9 -> proposer("bilan_" + vague + (naylaBlessee ? "_garde" : ""), null);
            }
        }
        partie.memoriserBilan(interventions.stream().filter(i -> i.tick() == null).map(Intervention::id).toList());
        return List.copyOf(interventions);
    }

    private boolean blesse(ResultatEscouade resultat, String heros) {
        return resultat.membres().stream().anyMatch(m -> m.etat().heros().equals(heros) && m.etat().pv() == 0);
    }

    private void proposer(String id, Integer tick) {
        if (partie.premiereReplique(id)) {
            interventions.add(new Intervention(id, tick));
        }
    }
}
