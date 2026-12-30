package com.kcdformes.domain.model;

public enum Difficulte {
    FACILE(1), NORMAL(3), DIFFICILE(5), INFERNAL(-1);

    // Une absence négative dure jusqu’à la fin de la mission.
    private final int vaguesAbsence;

    Difficulte(int vaguesAbsence) {
        this.vaguesAbsence = vaguesAbsence;
    }

    public int vaguesAbsence() {
        return vaguesAbsence;
    }
}
