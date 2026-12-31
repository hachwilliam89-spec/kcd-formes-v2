package com.kcdformes.domain.model;

import com.kcdformes.domain.service.CombatHeros.Ordre;
import java.util.List;

/** État individuel au bilan et dernier ordre donné entre deux vagues. */
public record MembreSolkar(Recrue etat, Ordre ordre) {
    public static final List<ProfilHeros> PROFILS = List.of(ProfilHeros.ZAHIR, ProfilHeros.NAYLA, ProfilHeros.IDRISS);

    public ProfilHeros profil() {
        return PROFILS.stream().filter(p -> p.id().equals(etat.heros())).findFirst().orElseThrow();
    }

    public List<Ordre> ordresPossibles() {
        if (etat.indisponibilite() != 0) {
            return List.of(Ordre.RESTER_AU_PALAIS);
        }
        if (etat.progression() == null) {
            return List.of(Ordre.DEPLOYER, Ordre.RESTER_AU_PALAIS);
        }
        return List.of(Ordre.DEPLOYER, Ordre.TENIR, Ordre.RESTER_AU_PALAIS);
    }

    public MembreSolkar commander(Ordre demande) {
        if (demande == null || !ordresPossibles().contains(demande)) {
            throw new IllegalArgumentException("Ordre indisponible pour " + etat.heros());
        }
        return new MembreSolkar(etat, demande);
    }

    public MembreSolkar apresVague(Recrue bilan) {
        return new MembreSolkar(bilan, bilan.progression() == null ? Ordre.RESTER_AU_PALAIS : ordre);
    }

    public enum Grade {
        RECRUE(0, 6, 0), RARE(3, 7, 1), LEGENDAIRE(6, 8, 2), DIVIN(9, 9, 3);

        private final int seuilXp;
        private final int puissanceEnDemis;
        private final int protection;

        Grade(int seuilXp, int puissanceEnDemis, int protection) {
            this.seuilXp = seuilXp;
            this.puissanceEnDemis = puissanceEnDemis;
            this.protection = protection;
        }
    }

    public Grade grade() {
        Grade acquis = Grade.RECRUE;
        for (Grade palier : Grade.values()) {
            if (palier.seuilXp > etat.xp()) break;
            acquis = palier;
        }
        return acquis;
    }

    public Integer xpProchainGrade() {
        for (Grade palier : Grade.values()) {
            if (palier.seuilXp > etat.xp()) return palier.seuilXp;
        }
        return null;
    }

    public int degats() {
        return profil().degats() * grade().puissanceEnDemis / 2;
    }

    public int riposte() {
        // La résistance réduit les pertes futures sans effacer les blessures déjà reçues.
        int base = profil() == ProfilHeros.ZAHIR ? 4 : 5;
        return base - grade().protection;
    }
}
