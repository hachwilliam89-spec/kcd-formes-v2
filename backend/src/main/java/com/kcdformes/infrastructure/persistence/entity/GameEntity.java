package com.kcdformes.infrastructure.persistence.entity;

import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.model.MembreSolkar;
import jakarta.persistence.*;
import org.hibernate.annotations.JdbcTypeCode;
import org.hibernate.type.SqlTypes;
import java.time.OffsetDateTime;
import java.util.UUID;
import java.util.Set;
import java.util.List;

@Entity
@Table(name = "games")
public class GameEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "player_id", nullable = false)
    private PlayerEntity player;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "castle_id", nullable = false)
    private CastleEntity castle;

    @Column(nullable = false, length = 20)
    private String status = "IN_PROGRESS";

    @Column(nullable = false, length = 20)
    private String mode = "SURVIE";

    @Enumerated(EnumType.STRING)
    @Column(length = 20)
    private Difficulte difficulte;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb")
    private Recrue recrue;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb", nullable = false)
    private List<MembreSolkar> escouade = List.of();

    @Column(name = "frappes_seuil", nullable = false)
    private int frappesSeuil;

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(columnDefinition = "jsonb", nullable = false)
    private Set<String> repliques = Set.of();

    @JdbcTypeCode(SqlTypes.JSON)
    @Column(name = "dernier_bilan", columnDefinition = "jsonb", nullable = false)
    private List<String> dernierBilan = List.of();

    // Carte de la partie (id du catalogue) : sert au classement par carte.
    @Column(name = "map_id", nullable = false, length = 30)
    private String mapId = "desert";

    @Column(name = "wave_number", nullable = false)
    private int waveNumber = 0;

    @Column(name = "gold_earned", nullable = false)
    private int goldEarned = 0;

    /** Solde d'or de cette partie (or par run, sans report entre parties). */
    @Column(nullable = false)
    private int gold = 0;

    /**
     * Graine aléatoire de cette partie, générée une seule fois à sa création
     * (voir GameService.createGame). Permet à WaveFactory de varier la
     * composition/l'ordre des vagues d'une partie à l'autre tout en restant
     * reproductible au sein d'une même partie (même seed + même numéro de
     * vague => même résultat si la vague est recalculée).
     */
    @Column(nullable = false)
    private long seed;

    /**
     * Vrai entre la fin d'une vague multiple de 5 et le choix effectif d'un bonus
     * par le joueur (voir BonusType / ChooseBonusUseCase) : bloque le lancement
     * d'une nouvelle vague (voir GameService.startWave) tant qu'il reste vrai.
     */
    @Column(name = "awaiting_bonus_choice", nullable = false)
    private boolean awaitingBonusChoice = false;

    /**
     * Verrou optimiste JPA : deux requêtes concurrentes qui chargent la même
     * version et tentent de sauvegarder chacune leur copie ne peuvent pas
     * toutes les deux réussir — la seconde échoue en
     * ObjectOptimisticLockingFailureException (mappée en 409, voir
     * GlobalExceptionHandler). Sans ça, un double-clic sur "lancer la vague"
     * simulait deux fois la même vague (même seed + même waveNumber) : or
     * doublé et château débité deux fois.
     */
    @Version
    @Column(nullable = false)
    private long version;

    @Column(name = "started_at", nullable = false, updatable = false)
    private OffsetDateTime startedAt = OffsetDateTime.now();

    @Column(name = "ended_at")
    private OffsetDateTime endedAt;

    // Getters & Setters
    public UUID getId() { return id; }
    public void setId(UUID id) { this.id = id; }

    public PlayerEntity getPlayer() { return player; }
    public void setPlayer(PlayerEntity player) { this.player = player; }

    public CastleEntity getCastle() { return castle; }
    public void setCastle(CastleEntity castle) { this.castle = castle; }

    public String getStatus() { return status; }
    public void setStatus(String status) { this.status = status; }
    public String getMode() { return mode; }
    public void setMode(String mode) { this.mode = mode; }
    public Difficulte getDifficulte() { return difficulte; }
    public void setDifficulte(Difficulte difficulte) { this.difficulte = difficulte; }
    public List<String> getDernierBilan() { return dernierBilan; }
    public void setDernierBilan(List<String> dernierBilan) { this.dernierBilan = dernierBilan; }
    public Set<String> getRepliques() { return repliques; }
    public void setRepliques(Set<String> repliques) { this.repliques = repliques; }
    public int getFrappesSeuil() { return frappesSeuil; }
    public void setFrappesSeuil(int frappesSeuil) { this.frappesSeuil = frappesSeuil; }
    public List<MembreSolkar> getEscouade() { return escouade; }
    public void setEscouade(List<MembreSolkar> escouade) { this.escouade = escouade; }
    public Recrue getRecrue() { return recrue; }
    public void setRecrue(Recrue recrue) { this.recrue = recrue; }
    public String getMapId() { return mapId; }
    public void setMapId(String mapId) { this.mapId = mapId; }

    public int getWaveNumber() { return waveNumber; }
    public void setWaveNumber(int waveNumber) { this.waveNumber = waveNumber; }

    public int getGoldEarned() { return goldEarned; }
    public void setGoldEarned(int goldEarned) { this.goldEarned = goldEarned; }

    public int getGold() { return gold; }
    public void setGold(int gold) { this.gold = gold; }

    public long getSeed() { return seed; }
    public void setSeed(long seed) { this.seed = seed; }

    public boolean isAwaitingBonusChoice() { return awaitingBonusChoice; }
    public void setAwaitingBonusChoice(boolean awaitingBonusChoice) { this.awaitingBonusChoice = awaitingBonusChoice; }

    public OffsetDateTime getStartedAt() { return startedAt; }
    public OffsetDateTime getEndedAt() { return endedAt; }
    public void setEndedAt(OffsetDateTime endedAt) { this.endedAt = endedAt; }
}
