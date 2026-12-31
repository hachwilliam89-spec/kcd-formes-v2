package com.kcdformes.domain.service;

import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.MembreSolkar;
import com.kcdformes.domain.model.Position;
import com.kcdformes.domain.model.SeuilSolkar;
import com.kcdformes.domain.service.CombatHeros.Ordre;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Set;
import java.util.stream.Collectors;

/** Une seule ouverture par vague. Le Dragon fixe ne figure jamais dans la liste des ennemis. */
public final class DragonSolaire {
    public enum Phase { ALERTE, SOUFFLE, VISEE, TRAIT, FRAPPE, RUPTURE, FERMETURE }
    public record Evenement(int tick, Phase phase, String heros, SeuilSolkar.Vue seuil) {}

    private static final int DELAI_SOUFFLE = 12;
    private static final int DELAI_OUVERTURE = 24;
    private final Position entree;
    private final Set<String> assaillants;
    private final int degatsSouffle;
    private final int degatsTrait;
    private final List<Evenement> journal = new ArrayList<>();
    private SeuilSolkar seuil;
    private CombatHeros cible;
    private CombatHeros arriere;
    private int debut;
    private boolean termine;

    DragonSolaire(Position entree, SeuilSolkar seuil, List<MembreSolkar> ordres, Difficulte difficulte) {
        this.entree = entree;
        this.seuil = seuil;
        this.degatsSouffle = difficulte == Difficulte.FACILE ? 5 : 10;
        this.degatsTrait = difficulte == Difficulte.FACILE ? 7 : 14;
        this.assaillants = ordres.stream().filter(m -> m.ordre() == Ordre.DEPLOYER)
                .map(m -> m.etat().heros()).collect(Collectors.toSet());
    }

    SeuilSolkar seuil() { return seuil; }
    List<Evenement> journal() { return List.copyOf(journal); }
    boolean enCours() { return cible != null && !termine; }

    private boolean attaque(CombatHeros heros) {
        return heros.auSeuil() && assaillants.contains(heros.profil().id());
    }

    void jouer(int tick, List<CombatHeros> groupe) {
        if (termine || seuil.ferme()) return;
        if (cible == null) {
            if (groupe.stream().noneMatch(this::attaque)) return;
            // Une garde au seuil prime, puis l’ordre stable place Zahir devant les autres.
            cible = groupe.stream().filter(CombatHeros::auSeuil).filter(h -> !attaque(h)).findFirst()
                    .orElseGet(() -> groupe.stream().filter(this::attaque).findFirst().orElseThrow());
            debut = tick;
            annoncer(tick, Phase.ALERTE, cible);
        } else if (tick == debut + DELAI_SOUFFLE) {
            if (cible.vivant()) {
                cible.subirAttaqueDragon(degatsSouffle);
                annoncer(tick, Phase.SOUFFLE, cible);
            }
        } else if (tick == debut + DELAI_SOUFFLE + 1) {
            // Le trait passe au-dessus de la première ligne. La garde ne détourne que le souffle.
            arriere = groupe.stream().filter(CombatHeros::exposeAuTrait)
                    .max(Comparator.comparingDouble(CombatHeros::progression)).orElse(null);
            if (arriere != null) annoncer(tick, Phase.VISEE, arriere);
        } else if (tick == debut + DELAI_OUVERTURE - 1) {
            if (arriere != null && arriere.vivant()) {
                arriere.subirAttaqueDragon(degatsTrait);
                annoncer(tick, Phase.TRAIT, arriere);
            }
        } else if (tick == debut + DELAI_OUVERTURE) {
            termine = true;
            // Le héros visé ne quitte la garde que si aucun allié ne peut prendre le relais.
            var assaillant = groupe.stream().filter(h -> h != cible && attaque(h)).findFirst().orElse(cible);
            if (attaque(assaillant)) frapper(tick, assaillant);
        }
    }

    private void frapper(int tick, CombatHeros heros) {
        heros.maintenirBorne();
        boolean premiereIntacte = !seuil.premiereBrisee();
        seuil = seuil.frapper();
        Phase phase = Phase.FRAPPE;
        if (seuil.ferme()) {
            phase = Phase.FERMETURE;
        } else if (premiereIntacte && seuil.premiereBrisee()) {
            phase = Phase.RUPTURE;
        }
        annoncer(tick, phase, heros);
    }

    private void annoncer(int tick, Phase phase, CombatHeros heros) {
        journal.add(new Evenement(tick, phase, heros.profil().id(), seuil.vue(entree)));
    }
}
