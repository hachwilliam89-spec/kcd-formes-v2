package com.kcdformes.infrastructure.persistence.repository;

import com.kcdformes.infrastructure.persistence.entity.PlayerEntity;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface PlayerJpaRepository extends JpaRepository<PlayerEntity, UUID> {
    /** Connexion par mot de passe : un invité n'en a pas. */
    Optional<PlayerEntity> findByUsernameAndGuestFalse(String username);
    Optional<PlayerEntity> findByEmail(String email);
    boolean existsByUsername(String username);
    boolean existsByEmail(String email);

    // Leaderboard (voir LeaderboardService) : tri secondaire par username pour
    // un ordre STABLE entre deux appels à bestWave égale — sans lui, deux
    // joueurs ex æquo pouvaient permuter d'un affichage à l'autre.
    List<PlayerEntity> findAllByGuestFalseOrderByBestWaveDescUsernameAsc(Pageable pageable);

    /** Nombre de comptes strictement meilleurs : rang = count + 1 (rang de compétition, les ex æquo partagent le rang). */
    long countByGuestFalseAndBestWaveGreaterThan(int bestWave);

    long countByGuestTrue();

    // La condition sur guest est dans la requête : deux demandes simultanées ne peuvent pas
    // réécrire un compte qui vient d'être créé.
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("UPDATE PlayerEntity p SET p.username = :username, p.email = :email, "
            + "p.passwordHash = :passwordHash, p.guest = false WHERE p.id = :id AND p.guest = true")
    int promoteGuest(@Param("id") UUID id, @Param("username") String username,
                     @Param("email") String email, @Param("passwordHash") String passwordHash);

    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("DELETE FROM PlayerEntity p WHERE p.guest = true AND p.createdAt < :limit")
    int deleteGuestsCreatedBefore(@Param("limit") OffsetDateTime limit);
}
