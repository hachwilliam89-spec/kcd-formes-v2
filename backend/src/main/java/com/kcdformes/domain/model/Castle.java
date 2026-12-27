package com.kcdformes.domain.model;

import java.util.UUID;

public class Castle {

    /** PV d'un château intact, identiques pour toutes les parties. */
    public static final int MAX_HP = 100;

    private final UUID id;
    private final UUID playerId;
    private String name;
    private int hp;
    private final int maxHp;
    private int level;

    public Castle(UUID playerId, String name) {
        this.id = UUID.randomUUID();
        this.playerId = playerId;
        this.name = name;
        this.hp = MAX_HP;
        this.maxHp = MAX_HP;
        this.level = 1;
    }

    public Castle(UUID id, UUID playerId, String name, int hp, int maxHp, int level) {
        this.id = id;
        this.playerId = playerId;
        this.name = name;
        this.hp = hp;
        this.maxHp = maxHp;
        this.level = level;
    }

    public void takeDamage(int damage) {
        this.hp = Math.max(0, this.hp - damage);
    }

    /** Répare entièrement le château (bonus CASTLE_REPAIR). */
    public void repair() {
        this.hp = maxHp;
    }

    public boolean isDestroyed() {
        return this.hp <= 0;
    }

    public double getHpPercentage() {
        return (double) hp / maxHp * 100;
    }

    public UUID getId() { return id; }
    public UUID getPlayerId() { return playerId; }
    public String getName() { return name; }
    public int getHp() { return hp; }
    public int getMaxHp() { return maxHp; }
    public int getLevel() { return level; }
}
