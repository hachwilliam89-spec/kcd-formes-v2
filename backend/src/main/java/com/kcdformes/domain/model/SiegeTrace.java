package com.kcdformes.domain.model;

import java.util.UUID;

/** Positions au moment du coup, y compris si l'assaillant ou la tour disparaît dans le tick. */
public record SiegeTrace(UUID enemyId, EnemyType type, double x, double y, double tx, double ty,
                         Kind kind, double radius) {
    public enum Kind { CONTACT, RAY, BURST, AURA }

    public static SiegeTrace hit(UUID id, EnemyType type, double x, double y, Tower target, Kind kind) {
        return new SiegeTrace(id, type, x, y, target.getX(), target.getY(), kind,
                kind == Kind.BURST ? type.aoeRadius : 0);
    }

    public static SiegeTrace aura(UUID id, EnemyType type, double x, double y) {
        return new SiegeTrace(id, type, x, y, x, y, Kind.AURA, type.auraRadius);
    }
}
