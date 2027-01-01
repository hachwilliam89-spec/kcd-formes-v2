package com.kcdformes.domain.port.out;

import java.time.Instant;
import java.util.UUID;

/** Joueurs invités : ni email ni mot de passe, hors classement, effacés après un délai. */
public interface GuestRepository {

    /** @return l'identifiant du nouvel invité. */
    UUID create(String username);

    long count();

    /**
     * Transforme l'invité en compte, sans toucher à sa progression.
     * @return faux si ce joueur n'est pas un invité : rien n'est alors modifié.
     */
    boolean promote(UUID guestId, String username, String email, String passwordHash);

    /** Efface ces invités, leurs parties et leurs scores. @return le nombre d'invités effacés. */
    int deleteCreatedBefore(Instant limit);
}
