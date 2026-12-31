package com.kcdformes.domain.service;

import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Enemy;
import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.Position;
import com.kcdformes.domain.model.MembreSolkar;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.model.SeasonalTerrain;

import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/** État d’une sortie au contact, limité à une vague et à une voie. */
public final class CombatHeros {
    private static final double DISTANCE_CONTACT = 0.65;
    private static final double ALLONGE_APRES_CROISEMENT = 1.5;
    private static final double POSITION_BORNE = 1.5;
    private static final double PORTEE_TRAIT = 6.0;
    private static final int REPARATION_MAX = 8;
    private static final double TOLERANCE_CONTACT = 1e-8;
    private static final int DEGATS_RIPOSTE = 7;
    private static final int INTERVALLE_LAMES_TICKS = 2;

    public enum Ordre { DEPLOYER, TENIR, RESTER_AU_PALAIS }

    public record Impact(UUID ennemi, int degatsInfliges, int degatsSubis, boolean ennemiElimine,
                         boolean riposteEsquivee) {}

    public record TickHeros(int tick, String heros, double x, double y, int pv, int pvMax,
                           boolean debutAttaque, Impact impact, int bouclier, int ouverture, int magie,
                           Eclipse eclipse, EnemyType duel) {}

    public enum Phase { SEISME, SOLEIL, LAMES }
    public record Cible(double x, double y) {}
    public record Eclipse(int charge, Phase phase, List<Cible> cibles) {}

    private final ProfilHeros profil;
    private final MembreSolkar.Grade grade;
    private SynergiesSolkar synergies;
    private int ouverture;
    private int magie;
    private final double limiteMarche;
    private final int degats;
    private final double portee;
    private final int riposte;
    private final List<Position> voie;
    private double progression;
    private int pv;
    private int pertesAuContact;
    private UUID ciblePreparee;
    private int tickImpact;
    private int repriseAuTick;
    private final boolean expedition;
    private Enemy adversaire;
    private int finDuel;
    private boolean maintienBorne;
    private boolean secondeLame;
    private boolean esquiveDisponible = true;

    CombatHeros(ProfilHeros profil, List<Position> voie, Recrue recrue) {
        this(profil, voie, recrue, Double.POSITIVE_INFINITY, profil.degats(), DISTANCE_CONTACT, DEGATS_RIPOSTE, MembreSolkar.Grade.RECRUE);
    }

    CombatHeros(MembreSolkar membre, List<Position> voie) {
        this(membre.profil(), voie, membre.etat(), membre.ordre() == Ordre.TENIR ? 0 : 10, membre.degats(),
                membre.profil() == ProfilHeros.IDRISS ? 2.8 : DISTANCE_CONTACT,
                membre.riposte(), membre.grade());
    }

    private CombatHeros(ProfilHeros profil, List<Position> voie, Recrue recrue, double marche,
                        int degats, double portee, int riposte, MembreSolkar.Grade grade) {
        this.expedition = Double.isFinite(marche);
        this.grade = grade;
        this.degats = degats;
        this.portee = portee;
        this.riposte = riposte;
        this.profil = profil;
        this.voie = voie;
        this.progression = recrue.progression() == null ? voie.size() - 1 : recrue.progression();
        // Une sortie franchit au plus un tronçon. Tenir permet de rester sous le feu des tours.
        this.limiteMarche = Math.max(portee, progression - marche);
        this.pv = recrue.pv();
        this.esquiveDisponible = recrue.esquiveDisponible();
    }

    public static TickHeros positionReprise(ProfilHeros profil, List<Position> voie, Recrue recrue) {
        return new CombatHeros(profil, voie, recrue).instantane(0, false, null);
    }

    ProfilHeros profil() { return profil; }
    MembreSolkar.Grade grade() { return grade; }
    boolean vivant() { return pv > 0; }
    double progression() { return progression; }

    void maintenirBorne() {
        maintienBorne = true;
        adversaire = null;
    }

    private void actualiserDuel(int tick) {
        if (adversaire != null && (!vivant() || adversaire.isDead() || tick >= finDuel)) {
            adversaire = null;
        }
    }

    boolean exposeAuTrait() {
        return vivant() && progression > POSITION_BORNE + DISTANCE_CONTACT && progression <= PORTEE_TRAIT;
    }

    boolean auSeuil() {
        return vivant() && progression <= POSITION_BORNE + portee;
    }

    void subirAttaqueDragon(int degats) {
        pv = Math.max(0, pv - degats);
    }

    boolean auContact(double cible) {
        return (expedition || progression >= cible)
                && Math.abs(progression - cible) <= DISTANCE_CONTACT + TOLERANCE_CONTACT;
    }

    Recrue bilan(Recrue recrue, Difficulte difficulte) {
        return recrue.apresSortie(pv, progression, esquiveDisponible, difficulte);
    }

    Recrue bilanEscouade(Recrue recrue, Difficulte difficulte) {
        // La cuirasse se reforme après le combat, sans réparer les brûlures du Dragon.
        if (profil != ProfilHeros.ZAHIR || !vivant()) return bilan(recrue, difficulte);
        int reparation = Math.min(REPARATION_MAX, pertesAuContact / 2);
        return recrue.apresSortie(pv + reparation, progression, esquiveDisponible, difficulte);
    }

    // Une seule rencontre par chevalier, même si plusieurs héros se croisent au même endroit.
    boolean retenirEnDuel(Enemy ennemi, double position, int tick, Set<UUID> rencontres) {
        if (!vivant() || maintienBorne) return false;
        actualiserDuel(tick);
        if (adversaire != null) return adversaire == ennemi;
        if (position > progression || !auContact(position) || !rencontres.add(ennemi.getId())) return false;
        adversaire = ennemi;
        // À 120 ms par tick, ne jamais dépasser trois ou cinq secondes.
        finDuel = tick + (ennemi.getType() == EnemyType.BRISEUR ? 41 : 25);
        return true;
    }

    double limiterAvanceEnnemie(double avant, double souhaitee) {
        if (maintienBorne || pv == 0 || avant > progression) {
            return souhaitee;
        }
        // Un ennemi déjà au contact garde son point d’appui au lieu de reculer.
        return Math.min(souhaitee, Math.max(avant, progression - DISTANCE_CONTACT));
    }

    TickHeros jouerTick(int tick, List<Enemy> ennemis, Map<UUID, Double> progressions,
                       Set<UUID> sortis, Set<UUID> horsVoie, SeasonalTerrain terrain, SynergiesSolkar groupe) {
        synergies = groupe;
        ouverture = 0;
        magie = 0;
        actualiserDuel(tick);
        if (adversaire != null && sortis.contains(adversaire.getId())) adversaire = null;
        if (maintienBorne || pv == 0) {
            return instantane(tick, false, null);
        }

        if (expedition && adversaire == null && progression > limiteMarche) {
            progression = Math.max(limiteMarche, progression - profil.vitesse());
        }
        Enemy ennemi = adversaire != null ? adversaire : ennemiDeTete(tick, ennemis, progressions, sortis, horsVoie);
        double progressionEnnemie = ennemi == null ? 0 : progressions.get(ennemi.getId());
        // Les héros restent sur la route, même au contact des bornes.
        if (!expedition && progression > limiteMarche) {
            double limite = Math.max(limiteMarche, progressionEnnemie + portee);
            progression = Math.min(progression, Math.max(limite, progression - profil.vitesse()));
        }

        double distance = progression - progressionEnnemie;
        // À la traversée, finir le geste engagé avant que la cible ne sorte de portée.
        boolean enCours = ennemi != null && ennemi.getId().equals(ciblePreparee);
        boolean auContact = ennemi != null && Math.abs(distance) <= portee + TOLERANCE_CONTACT;
        if (expedition && enCours && distance < 0 && distance >= -ALLONGE_APRES_CROISEMENT) auContact = true;
        if (!auContact || !enCours) {
            secondeLame = false;
            ciblePreparee = null;
        }
        if (!auContact) {
            return instantane(tick, false, null);
        }
        if (ciblePreparee == null && tick >= repriseAuTick) {
            ciblePreparee = ennemi.getId();
            tickImpact = tick + profil.preparationTicks();
            return instantane(tick, true, null);
        }
        if (ciblePreparee == null || tick < tickImpact) {
            return instantane(tick, false, null);
        }

        Impact impact = frapper(tick, ennemi, terrain, progressionEnnemie, groupe);
        return instantane(tick, false, impact);
    }

    private Impact frapper(int tick, Enemy ennemi, SeasonalTerrain terrain, double cible, SynergiesSolkar groupe) {
        if (profil == ProfilHeros.NAYLA) {
            if (!ennemi.getType().magicArmor) ouverture = groupe.ouverture(cible);
            magie = groupe.enchantement();
        }
        boolean ricochet = ennemi.getType().magicArmor && profil.technique() != ProfilHeros.Technique.FRAPPE_MAGIQUE;
        double physique = ricochet ? 0 : this.degats * (1 + ouverture / 100.0);
        int degats = (int) Math.round((physique + magie) * terrain.damageTakenFactor());
        int degatsInfliges = Math.min(ennemi.getCurrentHp(), degats);
        ennemi.takeDamage(degatsInfliges);
        boolean ennemiElimine = ennemi.isDead();
        // Si une tour achève la cible entre les lames, la récupération part du dernier coup porté.
        repriseAuTick = tick + profil.recuperationTicks();
        boolean doubleSabre = profil.technique() == ProfilHeros.Technique.DOUBLE_SABRE;
        if (doubleSabre && !secondeLame && !ennemiElimine) {
            secondeLame = true;
            tickImpact = tick + INTERVALLE_LAMES_TICKS;
            return new Impact(ennemi.getId(), degatsInfliges, 0, false, false);
        }

        ciblePreparee = null;
        secondeLame = false;
        boolean esquive = false;
        if (doubleSabre && !ennemiElimine) {
            esquive = esquiveDisponible;
            esquiveDisponible = !esquiveDisponible;
        }
        int degatsSubis = 0;
        if (!ennemiElimine && !esquive && auContact(cible)) {
            degatsSubis = Math.min(pv, groupe.riposte(tick, this, cible, riposte));
        }
        pv -= degatsSubis;
        pertesAuContact += degatsSubis;
        return new Impact(ennemi.getId(), degatsInfliges, degatsSubis, ennemiElimine, esquive);
    }

    private Enemy ennemiDeTete(int tick, List<Enemy> ennemis, Map<UUID, Double> progressions,
                               Set<UUID> sortis, Set<UUID> horsVoie) {
        Enemy premier = null;
        double progressionPremier = -1;
        for (Enemy ennemi : ennemis) {
            if (ennemi.isDead() || tick <= ennemi.getSpawnDelayTicks()
                    || sortis.contains(ennemi.getId()) || horsVoie.contains(ennemi.getId())) {
                continue;
            }
            double position = progressions.get(ennemi.getId());
            if (expedition && ennemi.getId().equals(ciblePreparee) && position <= progression + ALLONGE_APRES_CROISEMENT) {
                return ennemi;
            }
            // Idriss vise en priorité une armure enchantée à portée, sans traverser la ligne adverse.
            if (portee > DISTANCE_CONTACT && ennemi.getType().magicArmor && position <= progression
                    && progression - position <= portee + TOLERANCE_CONTACT) {
                return ennemi;
            }
            if (position <= progression && position > progressionPremier) {
                premier = ennemi;
                progressionPremier = position;
            }
        }
        return premier;
    }

    private TickHeros instantane(int tick, boolean debutAttaque, Impact impact) {
        int indice = (int) Math.floor(progression);
        Position depart = voie.get(indice);
        Position arrivee = voie.get(Math.min(indice + 1, voie.size() - 1));
        double fraction = progression - indice;
        double x = depart.x() + (arrivee.x() - depart.x()) * fraction;
        double y = depart.y() + (arrivee.y() - depart.y()) * fraction;
        boolean meneur = profil == ProfilHeros.ZAHIR && synergies != null;
        return new TickHeros(tick, profil.id(), x, y, pv, profil.pvMax(), debutAttaque, impact,
                meneur ? synergies.bouclier() : 0, ouverture, magie, meneur ? synergies.eclipse() : null,
                adversaire == null ? null : adversaire.getType());
    }
}
