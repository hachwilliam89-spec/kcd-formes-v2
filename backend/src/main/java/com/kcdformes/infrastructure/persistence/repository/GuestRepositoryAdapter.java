package com.kcdformes.infrastructure.persistence.repository;

import com.kcdformes.domain.port.out.GuestRepository;
import com.kcdformes.infrastructure.persistence.entity.PlayerEntity;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.UUID;

/** Adapte le port GuestRepository à JPA : les invités partagent la table players avec les comptes. */
@Component
public class GuestRepositoryAdapter implements GuestRepository {

    private final PlayerJpaRepository playerJpaRepository;
    private final GameJpaRepository gameJpaRepository;

    public GuestRepositoryAdapter(PlayerJpaRepository playerJpaRepository, GameJpaRepository gameJpaRepository) {
        this.playerJpaRepository = playerJpaRepository;
        this.gameJpaRepository = gameJpaRepository;
    }

    @Override
    public UUID create(String username) {
        PlayerEntity guest = new PlayerEntity();
        guest.setUsername(username);
        guest.setGuest(true);
        return playerJpaRepository.save(guest).getId();
    }

    @Override
    public long count() {
        return playerJpaRepository.countByGuestTrue();
    }

    @Override
    public boolean promote(UUID guestId, String username, String email, String passwordHash) {
        return playerJpaRepository.promoteGuest(guestId, username, email, passwordHash) == 1;
    }

    @Override
    public int deleteCreatedBefore(Instant limit) {
        OffsetDateTime createdBefore = limit.atOffset(ZoneOffset.UTC);
        // Les parties d'abord : leur clé étrangère vers players ne se supprime pas en cascade,
        // au contraire de celles des châteaux et des scores.
        gameJpaRepository.deleteOfGuestsCreatedBefore(createdBefore);
        return playerJpaRepository.deleteGuestsCreatedBefore(createdBefore);
    }
}
