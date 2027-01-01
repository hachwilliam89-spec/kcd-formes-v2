package com.kcdformes.domain.exception;

/** Trop d'invités en même temps : l'essai sans compte est suspendu, l'inscription reste ouverte. */
public class GuestLimitReachedException extends RuntimeException {
    public GuestLimitReachedException() {
        super("L’essai sans compte est complet pour le moment. Tu peux créer un compte pour jouer.");
    }
}
