package com.kcdformes.domain.port.out;

import java.util.Optional;
import java.util.UUID;

/** Comptes et identifiants de connexion. Seul le hachage du mot de passe circule ici. */
public interface AccountRepository {

    record Account(UUID id, String username, String passwordHash) {}

    boolean existsByUsername(String username);

    boolean existsByEmail(String email);

    Optional<Account> findByUsername(String username);

    Account create(String username, String email, String passwordHash);
}
