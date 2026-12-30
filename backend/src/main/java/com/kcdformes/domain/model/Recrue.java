package com.kcdformes.domain.model;

/** La progression suit la voie depuis la brèche. Une position absente désigne le palais. */
public record Recrue(String heros, int pv, Double progression, int xp, int indisponibilite,
                     boolean esquiveDisponible) {
    public static Recrue nouvelle(ProfilHeros profil) {
        return new Recrue(profil.id(), profil.pvMax(), null, 0, 0, true);
    }

    public Recrue apresSortie(int vie, double position, boolean esquive, Difficulte difficulte) {
        if (vie == 0) {
            return new Recrue(heros, 0, null, xp, difficulte.vaguesAbsence(), true);
        }
        return new Recrue(heros, vie, position, xp + 1, 0, esquive);
    }

    public Recrue auPalais(ProfilHeros profil) {
        if (indisponibilite == 1) {
            return new Recrue(heros, profil.pvMax(), null, xp, 0, true);
        }
        int reste = indisponibilite > 0 ? indisponibilite - 1 : indisponibilite;
        return new Recrue(heros, pv, null, xp, reste, esquiveDisponible);
    }
}
