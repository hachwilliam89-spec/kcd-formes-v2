package com.kcdformes.infrastructure.persistence.repository;

import com.kcdformes.domain.port.out.AccountRepository;
import com.kcdformes.domain.port.out.PlayerRepository;
import com.kcdformes.infrastructure.persistence.entity.PlayerEntity;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Component;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/** Adapte à JPA les deux ports servis par la table players : profil et compte. */
@Component
public class PlayerRepositoryAdapter implements PlayerRepository, AccountRepository {

    private final PlayerJpaRepository playerJpaRepository;

    public PlayerRepositoryAdapter(PlayerJpaRepository playerJpaRepository) {
        this.playerJpaRepository = playerJpaRepository;
    }

    @Override
    public Optional<PlayerData> findById(UUID id) {
        return playerJpaRepository.findById(id).map(PlayerRepositoryAdapter::toPlayer);
    }

    @Override
    public void updateBestWave(UUID playerId, int bestWave) {
        playerJpaRepository.findById(playerId).ifPresent(player -> {
            player.setBestWave(bestWave);
            playerJpaRepository.save(player);
        });
    }

    @Override
    public List<PlayerData> findTopByBestWave(int limit) {
        return playerJpaRepository.findAllByGuestFalseOrderByBestWaveDescUsernameAsc(PageRequest.of(0, limit)).stream()
                .map(PlayerRepositoryAdapter::toPlayer)
                .toList();
    }

    @Override
    public long countWithBestWaveAbove(int bestWave) {
        return playerJpaRepository.countByGuestFalseAndBestWaveGreaterThan(bestWave);
    }

    @Override
    public boolean existsByUsername(String username) {
        return playerJpaRepository.existsByUsername(username);
    }

    @Override
    public boolean existsByEmail(String email) {
        return playerJpaRepository.existsByEmail(email);
    }

    @Override
    public Optional<Account> findByUsername(String username) {
        return playerJpaRepository.findByUsernameAndGuestFalse(username).map(PlayerRepositoryAdapter::toAccount);
    }

    @Override
    public Account create(String username, String email, String passwordHash) {
        PlayerEntity player = new PlayerEntity();
        player.setUsername(username);
        player.setEmail(email);
        player.setPasswordHash(passwordHash);
        return toAccount(playerJpaRepository.save(player));
    }

    private static PlayerData toPlayer(PlayerEntity player) {
        return new PlayerData(player.getId(), player.getUsername(), player.getElo(), player.getBestWave(),
                player.isGuest());
    }

    private static Account toAccount(PlayerEntity player) {
        return new Account(player.getId(), player.getUsername(), player.getPasswordHash());
    }
}
