package com.kcdformes.domain.service;

import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Enemy;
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
    private static final double TOLERANCE_CONTACT = 1e-8;
    private static final int DEGATS_RIPOSTE = 7;
    private static final int INTERVALLE_LAMES_TICKS = 2;

    public enum Ordre { DEPLOYER, TENIR, RESTER_AU_PALAIS }

    public record Impact(UUID ennemi, int degatsInfliges, int degatsSubis, boolean ennemiElimine,
                         boolean riposteEsquivee) {}

    public record TickHeros(int tick, String heros, double x, double y, int pv, int pvMax,
                           boolean debutAttaque, Impact impact) {}

    private final ProfilHeros profil;
    private final double limiteMarche;
    private final int degats;
    private final double portee;
    private final int riposte;
    private final List<Position> voie;
    private double progression;
    private int pv;
    private UUID ciblePreparee;
    private int tickImpact;
    private int repriseAuTick;
    private boolean secondeLame;
    private boolean esquiveDisponible = true;

    CombatHeros(ProfilHeros profil, List<Position> voie, Recrue recrue) {
        this(profil, voie, recrue, Double.POSITIVE_INFINITY, profil.degats(), DISTANCE_CONTACT, DEGATS_RIPOSTE);
    }

    CombatHeros(MembreSolkar membre, List<Position> voie) {
        this(membre.profil(), voie, membre.etat(), membre.ordre() == Ordre.TENIR ? 0 : 10, membre.degats(),
                membre.profil() == ProfilHeros.IDRISS ? 2.8 : DISTANCE_CONTACT,
                membre.riposte());
    }

    private CombatHeros(ProfilHeros profil, List<Position> voie, Recrue recrue, double marche,
                        int degats, double portee, int riposte) {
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

    Recrue bilan(Recrue recrue, Difficulte difficulte) {
        return recrue.apresSortie(pv, progression, esquiveDisponible, difficulte);
    }

    double limiterAvanceEnnemie(double avant, double souhaitee) {
        if (pv == 0 || avant > progression) {
            return souhaitee;
        }
        // Un ennemi déjà au contact garde son point d’appui au lieu de reculer.
        return Math.min(souhaitee, Math.max(avant, progression - DISTANCE_CONTACT));
    }

    TickHeros jouerTick(int tick, List<Enemy> ennemis, Map<UUID, Double> progressions,
                       Set<UUID> sortis, Set<UUID> horsVoie, SeasonalTerrain terrain) {
        if (pv == 0) {
            return instantane(tick, false, null);
        }

        Enemy ennemi = ennemiDeTete(tick, ennemis, progressions, sortis, horsVoie);
        double progressionEnnemie = ennemi == null ? 0 : progressions.get(ennemi.getId());
        // L’expédition reste devant le portail tant que la fermeture n’est pas jouable.
        if (progression > limiteMarche) {
            double limite = Math.max(limiteMarche, progressionEnnemie + portee);
            progression = Math.min(progression, Math.max(limite, progression - profil.vitesse()));
        }

        double distance = progression - progressionEnnemie;
        boolean auContact = ennemi != null && distance <= portee + TOLERANCE_CONTACT;
        if (!auContact || !ennemi.getId().equals(ciblePreparee)) {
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

        Impact impact = frapper(tick, ennemi, terrain, distance <= DISTANCE_CONTACT + TOLERANCE_CONTACT);
        return instantane(tick, false, impact);
    }

    private Impact frapper(int tick, Enemy ennemi, SeasonalTerrain terrain, boolean expose) {
        boolean ricochet = ennemi.getType().magicArmor && profil.technique() != ProfilHeros.Technique.FRAPPE_MAGIQUE;
        int degats = ricochet ? 0 : (int) Math.round(this.degats * terrain.damageTakenFactor());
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
        int degatsSubis = ennemiElimine || esquive || !expose ? 0 : Math.min(pv, riposte);
        pv -= degatsSubis;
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
        return new TickHeros(tick, profil.id(), x, y, pv, profil.pvMax(), debutAttaque, impact);
    }
}
