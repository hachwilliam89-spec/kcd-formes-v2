package com.kcdformes.infrastructure.persistence.repository;

import com.kcdformes.infrastructure.persistence.entity.GameEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public interface GameJpaRepository extends JpaRepository<GameEntity, UUID> {
    List<GameEntity> findAllByPlayerIdOrderByStartedAtDesc(UUID playerId);

    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("DELETE FROM GameEntity g WHERE g.player.id = :playerId")
    void deleteAllOfPlayer(@Param("playerId") UUID playerId);

    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("DELETE FROM GameEntity g WHERE g.player.id IN "
            + "(SELECT p.id FROM PlayerEntity p WHERE p.guest = true AND p.createdAt < :limit)")
    void deleteOfGuestsCreatedBefore(@Param("limit") OffsetDateTime limit);
}
