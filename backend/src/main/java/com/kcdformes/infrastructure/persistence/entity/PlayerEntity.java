package com.kcdformes.infrastructure.persistence.entity;

import jakarta.persistence.*;
import java.time.OffsetDateTime;
import java.util.UUID;

@Entity
@Table(name = "players")
public class PlayerEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @Column(unique = true, nullable = false, length = 50)
    private String username;

    // Email et mot de passe absents chez un invité seulement (contrainte ck_players_credentials).
    @Column(unique = true)
    private String email;

    @Column(name = "password_hash")
    private String passwordHash;

    /** Joue sans compte : hors classement, effacé après expiration de son jeton. */
    @Column(nullable = false)
    private boolean guest = false;

    @Column(nullable = false)
    private int gems = 0;

    @Column(nullable = false)
    private int elo = 1000;

    /** Progression méta : la vague la plus loin jamais atteinte (score, base des déblocages). */
    @Column(name = "best_wave", nullable = false)
    private int bestWave = 0;

    @Column(name = "created_at", nullable = false, updatable = false)
    private OffsetDateTime createdAt = OffsetDateTime.now();

    // Getters & Setters
    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }

    public String getUsername() { return username; }
    public void setUsername(String username) { this.username = username; }

    public String getEmail() { return email; }
    public void setEmail(String email) { this.email = email; }

    public String getPasswordHash() { return passwordHash; }
    public void setPasswordHash(String passwordHash) { this.passwordHash = passwordHash; }

    public boolean isGuest() { return guest; }
    public void setGuest(boolean guest) { this.guest = guest; }

    public int getGems() { return gems; }
    public void setGems(int gems) { this.gems = gems; }

    public int getElo() { return elo; }
    public void setElo(int elo) { this.elo = elo; }

    public int getBestWave() { return bestWave; }
    public void setBestWave(int bestWave) { this.bestWave = bestWave; }

    public OffsetDateTime getCreatedAt() { return createdAt; }
}
