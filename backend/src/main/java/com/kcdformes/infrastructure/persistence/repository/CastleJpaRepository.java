package com.kcdformes.infrastructure.persistence.repository;

import com.kcdformes.infrastructure.persistence.entity.CastleEntity;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface CastleJpaRepository extends JpaRepository<CastleEntity, UUID> {
    Optional<CastleEntity> findByPlayerIdAndId(UUID playerId, UUID castleId);
    List<CastleEntity> findAllByPlayerId(UUID playerId);

    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("DELETE FROM CastleEntity c WHERE c.player.id = :playerId")
    void deleteAllOfPlayer(@Param("playerId") UUID playerId);
}
