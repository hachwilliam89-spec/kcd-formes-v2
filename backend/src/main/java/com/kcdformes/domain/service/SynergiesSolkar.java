package com.kcdformes.domain.service;

import com.kcdformes.domain.model.Enemy;
import com.kcdformes.domain.model.MembreSolkar.Grade;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.service.CombatHeros.Cible;
import com.kcdformes.domain.service.CombatHeros.Eclipse;
import com.kcdformes.domain.service.CombatHeros.Phase;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/** Les distances suivent la route : deux lacets voisins ne forment pas une ligne de front. */
final class SynergiesSolkar {
    private static final double PORTEE = 3.0;
    private static final int CHARGE = 12;
    private static final int DEGATS_PAR_PHASE = 108;
    private final CombatHeros zahir;
    private final CombatHeros nayla;
    private final CombatHeros idriss;
    private int charge;
    private int declenchement;
    private List<Enemy> immobilises = List.of();
    private Eclipse eclipse;
    private int bouclier;
    private int recharge;
    private int prochaineParade;

    SynergiesSolkar(List<CombatHeros> groupe) {
        zahir = chercher(groupe, ProfilHeros.ZAHIR);
        nayla = chercher(groupe, ProfilHeros.NAYLA);
        idriss = chercher(groupe, ProfilHeros.IDRISS);
    }

    private static CombatHeros chercher(List<CombatHeros> groupe, ProfilHeros profil) {
        for (var heros : groupe) {
            if (heros.profil() == profil) return heros;
        }
        return null;
    }

    private boolean proches(CombatHeros a, CombatHeros b) {
        return a != null && b != null && a.vivant() && b.vivant()
                && Math.abs(a.progression() - b.progression()) <= PORTEE;
    }

    private Grade rang(CombatHeros a, CombatHeros b) {
        if (!proches(a, b)) return Grade.RECRUE;
        return a.grade().compareTo(b.grade()) <= 0 ? a.grade() : b.grade();
    }

    void preparer(int tick) {
        // Une chute au tick précédent libère la route avant le prochain déplacement.
        if (!immobilises.isEmpty() && !trioDivin()) {
            immobilises = List.of();
        }
        var grade = rang(zahir, idriss);
        if (grade == Grade.RECRUE) {
            bouclier = 0;
        } else if (tick >= recharge) {
            bouclier = grade == Grade.RARE ? 3 : 4;
            recharge = tick + 80;
        }
    }

    int bouclier() {
        return bouclier;
    }

    private boolean garde(CombatHeros allie, double cible) {
        return allie != zahir && proches(zahir, allie) && zahir.auContact(cible);
    }

    int riposte(int tick, CombatHeros heros, double cible, int cout) {
        if (heros == zahir) {
            int absorbe = Math.min(bouclier, cout);
            bouclier -= absorbe;
            return cout - absorbe;
        }
        if (tick >= prochaineParade && garde(heros, cible)) {
            prochaineParade = tick + 16;
            return Math.max(0, cout - 1);
        }
        return cout;
    }

    int ouverture(double cible) {
        if (!garde(nayla, cible)) return 0;
        return switch (rang(nayla, zahir)) {
            case RECRUE -> 0;
            case RARE -> 30;
            case LEGENDAIRE, DIVIN -> 45;
        };
    }

    int enchantement() {
        return switch (rang(nayla, idriss)) {
            case RECRUE -> 0;
            case RARE -> 12;
            case LEGENDAIRE, DIVIN -> 18;
        };
    }

    Eclipse eclipse() { return eclipse; }

    void interrompreEclipse() {
        eclipse = null;
        immobilises = List.of();
    }

    boolean immobilise(Enemy ennemi) {
        return immobilises.contains(ennemi);
    }

    private boolean trioDivin() {
        return rang(zahir, nayla) == Grade.DIVIN && rang(zahir, idriss) == Grade.DIVIN
                && proches(nayla, idriss);
    }

    void avancerEclipse(int tick, List<Enemy> ennemis, Map<UUID, Double> positions,
                        Set<UUID> sortis, Set<UUID> horsVoie, List<UUID> morts) {
        eclipse = null;
        if (declenchement != 0) {
            poursuivre(tick - declenchement, morts);
            return;
        }
        if (!trioDivin()) {
            charge = 0;
            return;
        }
        var cibles = ennemis.stream().filter(e -> !e.isDead() && tick > e.getSpawnDelayTicks()
                && !sortis.contains(e.getId()) && !horsVoie.contains(e.getId())
                && Math.abs(positions.get(e.getId()) - zahir.progression()) <= PORTEE).toList();
        if (!cibles.isEmpty()) charge++;
        if (charge < CHARGE) {
            eclipse = new Eclipse(charge * 100 / CHARGE, null, List.of());
            return;
        }
        immobilises = cibles;
        declenchement = tick;
        annoncer(Phase.SEISME);
    }

    // Le séisme verrouille les cibles une seule fois. Les nouveaux arrivants restent mobiles.
    private void poursuivre(int delai, List<UUID> morts) {
        if (immobilises.isEmpty() || (delai != 3 && delai != 6)) return;
        annoncer(delai == 3 ? Phase.SOLEIL : Phase.LAMES);
        for (var ennemi : immobilises) {
            if (ennemi.isDead()) continue;
            // Les lames restent enchantées pour toute la durée de l’Éclipse.
            ennemi.takeDamage(DEGATS_PAR_PHASE);
            if (ennemi.isDead()) morts.add(ennemi.getId());
        }
        if (delai == 6) immobilises = List.of();
    }

    private void annoncer(Phase phase) {
        var cibles = immobilises.stream().filter(e -> !e.isDead())
                .map(e -> new Cible(e.getX(), e.getY())).toList();
        eclipse = new Eclipse(100, phase, cibles);
    }
}
