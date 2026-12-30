package com.kcdformes.domain.model;

/** Deux bornes successives. La progression appartient à la partie, même après un repli. */
public record SeuilSolkar(int frappes) {
    public static final int DERNIERE_VAGUE = 10;
    public static final SeuilSolkar INTACT = new SeuilSolkar(0);
    private static final int SOLIDITE = 2;

    public SeuilSolkar {
        if (frappes < 0 || frappes > 2 * SOLIDITE) throw new IllegalArgumentException("Seuil invalide");
    }

    public boolean premiereBrisee() { return frappes >= SOLIDITE; }
    public boolean ferme() { return frappes == 2 * SOLIDITE; }
    public SeuilSolkar frapper() { return new SeuilSolkar(frappes + 1); }

    public record Vue(Position position, int premiere, int seconde, int maximum, boolean ferme, int limite) {}

    public Vue vue(Position entree) {
        return new Vue(entree, Math.max(0, SOLIDITE - frappes), Math.min(SOLIDITE, 2 * SOLIDITE - frappes),
                SOLIDITE, ferme(), DERNIERE_VAGUE);
    }
}
