package com.kcdformes.domain.model;

/** Données d’un héros pour le premier combat de campagne au contact. */
public record ProfilHeros(String id, int pvMax, double vitesse, int degats, int preparationTicks,
                         int recuperationTicks, Technique technique) {
    public enum Technique { FRAPPE_SIMPLE, DOUBLE_SABRE }

    // Valeurs de départ du prototype, indépendantes de l’équilibrage de la Survie.
    public static final ProfilHeros ZAHIR = new ProfilHeros("zahir", 84, 0.18, 24, 3, 5);
    public static final ProfilHeros NAYLA = new ProfilHeros("nayla", 56, 0.24, 12, 2, 3, Technique.DOUBLE_SABRE);
    // Idriss reprend le profil de référence tant que son combat propre reste à définir.
    public static final ProfilHeros IDRISS = new ProfilHeros("idriss", ZAHIR.pvMax(), ZAHIR.vitesse(),
            ZAHIR.degats(), ZAHIR.preparationTicks(), ZAHIR.recuperationTicks());

    public ProfilHeros(String id, int pvMax, double vitesse, int degats, int preparationTicks, int recuperationTicks) {
        this(id, pvMax, vitesse, degats, preparationTicks, recuperationTicks, Technique.FRAPPE_SIMPLE);
    }

    public ProfilHeros {
        if (id == null || id.isBlank() || pvMax <= 0 || !Double.isFinite(vitesse) || vitesse <= 0
                || degats <= 0 || preparationTicks <= 0 || recuperationTicks <= 0 || technique == null) {
            throw new IllegalArgumentException("Profil de héros invalide");
        }
    }
}
