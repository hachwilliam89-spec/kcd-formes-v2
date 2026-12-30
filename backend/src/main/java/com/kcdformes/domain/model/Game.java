package com.kcdformes.domain.model;

import com.kcdformes.domain.exception.BonusChoicePendingException;
import com.kcdformes.domain.exception.GameAlreadyFinishedException;
import com.kcdformes.domain.exception.InsufficientGoldException;

import java.time.OffsetDateTime;
import java.util.HashSet;
import java.util.Set;
import java.util.List;
import java.util.Map;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import java.util.UUID;

/**
 * Partie solo : or, vagues, statut et paliers de bonus. La carte (tours posées)
 * est chargée à part, voir GameRepository.
 */
public class Game {

    public enum ModePartie {
        SURVIE, HISTOIRE;

        public void verifierCarte(String carte) {
            if (this == HISTOIRE && !MapCatalog.DEFAULT_MAP_ID.equals(carte)) {
                throw new IllegalArgumentException("La campagne commence à Solkar");
            }
        }
    }

    private static final Map<String, ProfilHeros> HEROS_SOLKAR = Map.of(
            ProfilHeros.ZAHIR.id(), ProfilHeros.ZAHIR,
            ProfilHeros.NAYLA.id(), ProfilHeros.NAYLA,
            ProfilHeros.IDRISS.id(), ProfilHeros.IDRISS);

    /**
     * Or accordé à chaque nouvelle partie. Pas de report d'une partie à l'autre.
     * Remonté de 100 à 250 (retour d'expérience) : 100 ne permettait de poser
     * qu'1-2 tours d'entrée de gamme, ce qui rendait les premières vagues trop
     * punitives avant même d'avoir pu réinvestir de l'or gagné en jeu.
     */
    public static final int STARTING_GOLD = 250;

    /** Cadence des paliers de bonus (voir BonusType) : toutes les BONUS_MILESTONE_INTERVAL vagues. */
    private static final int BONUS_MILESTONE_INTERVAL = 5;

    /**
     * Montant de base du bonus GOLD_INJECTION, multiplié par la vague atteinte :
     * une valeur fixe deviendrait négligeable en milieu/fin de partie, alors que
     * l'or gagné par vague croît avec le nombre d'ennemis (voir WaveFactory) et
     * leurs goldReward (voir EnemyType).
     */
    private static final int GOLD_INJECTION_PER_WAVE = 40;

    /** Valeurs d'une partie relues depuis le stockage. */
    public record Progress(GameStatus status, int waveNumber, int gold, int goldEarned,
                           boolean awaitingBonusChoice, OffsetDateTime endedAt) {}

    private final UUID id;
    private final UUID playerId;
    private final Castle castle;
    private final String mapId;
    /** Fixe la composition des vagues : variée d'une partie à l'autre, reproductible au sein d'une partie. */
    private final long seed;
    private ModePartie mode;
    private Difficulte difficulte;
    private Recrue recrue;
    private List<MembreSolkar> escouade;
    private SeuilSolkar seuil;
    private final Set<String> repliques;
    private List<String> dernierBilan;
    private GameStatus status;
    private int waveNumber;
    private int gold;
    private int goldEarned;
    private boolean awaitingBonusChoice;
    private OffsetDateTime endedAt;

    public Game(UUID id, UUID playerId, Castle castle, String mapId, long seed, ModePartie mode, Progress progress) {
        this(id, playerId, castle, mapId, seed, mode, progress,
                mode == ModePartie.HISTOIRE ? Difficulte.NORMAL : null, null, Set.of(), List.of(), List.of());
    }

    public Game(UUID id, UUID playerId, Castle castle, String mapId, long seed, ModePartie mode, Progress progress,
                Difficulte difficulte, Recrue recrue, Set<String> repliques, List<String> dernierBilan, List<MembreSolkar> escouade) {
        this(id, playerId, castle, mapId, seed, mode, progress, difficulte, recrue, repliques, dernierBilan,
                escouade, SeuilSolkar.INTACT);
    }

    public Game(UUID id, UUID playerId, Castle castle, String mapId, long seed, ModePartie mode, Progress progress,
                Difficulte difficulte, Recrue recrue, Set<String> repliques, List<String> dernierBilan,
                List<MembreSolkar> escouade, SeuilSolkar seuil) {
        this.seuil = seuil;
        this.escouade = List.copyOf(escouade);
        this.dernierBilan = List.copyOf(dernierBilan);
        this.repliques = new HashSet<>(repliques);
        this.difficulte = difficulte;
        this.recrue = recrue;
        this.id = id;
        this.playerId = playerId;
        this.castle = castle;
        this.mapId = mapId;
        this.seed = seed;
        this.mode = mode;
        this.status = progress.status();
        this.waveNumber = progress.waveNumber();
        this.gold = progress.gold();
        this.goldEarned = progress.goldEarned();
        this.awaitingBonusChoice = progress.awaitingBonusChoice();
        this.endedAt = progress.endedAt();
    }

    public boolean belongsTo(UUID candidateId) {
        return playerId.equals(candidateId);
    }

    /**
     * Rejette toute action de jeu sur une partie terminée. Sans ce garde-fou, un
     * joueur pouvait relancer des vagues après une défaite et continuer à faire
     * monter son bestWave (voir GameAlreadyFinishedException).
     */
    public void requireInProgress() {
        if (status != GameStatus.IN_PROGRESS) {
            throw new GameAlreadyFinishedException(id, status.name());
        }
    }

    public void verifierVagueSurvie() {
        requireInProgress();
        if (mode == ModePartie.HISTOIRE) {
            throw new IllegalArgumentException("Une partie Histoire se joue avec les ordres de mission");
        }
        requireNoPendingBonus();
    }

    /**
     * Un palier de bonus en attente bloque la vague suivante jusqu'au choix du
     * joueur, plutôt que de laisser le palier passer inaperçu.
     */
    public void requireNoPendingBonus() {
        if (awaitingBonusChoice) {
            throw new BonusChoicePendingException(id);
        }
    }

    public void requireGold(int cost) {
        if (gold < cost) {
            throw new InsufficientGoldException(cost, gold);
        }
    }

    public void spendGold(int cost) {
        requireGold(cost);
        gold -= cost;
    }

    public int progressionTours(int recordSurvie) {
        return mode == ModePartie.HISTOIRE ? nextWaveNumber() : recordSurvie;
    }

    public List<TowerType> toursDisponibles(int recordSurvie) {
        int progression = progressionTours(recordSurvie);
        return List.of(TowerType.values()).stream().filter(type -> type.unlockWave <= progression).toList();
    }

    public int nextWaveNumber() {
        return waveNumber + 1;
    }

    /**
     * Enregistre la fin d'une vague, dont les dégâts sont déjà appliqués au château.
     * Pas de palier de bonus sur une défaite : la partie est finie.
     */
    public void completeWave(int waveGold, OffsetDateTime completedAt) {
        waveNumber = nextWaveNumber();
        gold += waveGold;
        goldEarned += waveGold;
        if (castle.isDestroyed()) {
            status = GameStatus.DEFEAT;
            endedAt = completedAt;
        } else if (mode == ModePartie.SURVIE && waveNumber % BONUS_MILESTONE_INTERVAL == 0) {
            awaitingBonusChoice = true;
        }
    }

    /** Une sauvegarde antérieure garde la recrue choisie. Les deux autres commencent au palais. */
    public List<MembreSolkar> effectif() {
        if (mode != ModePartie.HISTOIRE || !escouade.isEmpty()) {
            return escouade;
        }
        return MembreSolkar.PROFILS.stream().map(profil -> {
            Recrue etat = recrue != null && recrue.heros().equals(profil.id()) ? recrue : Recrue.nouvelle(profil);
            return new MembreSolkar(etat, etat.progression() == null ? Ordre.RESTER_AU_PALAIS : Ordre.DEPLOYER);
        }).toList();
    }

    public List<MembreSolkar> preparerEscouade(Map<String, Ordre> ordres, int vague) {
        requireInProgress();
        if (mode != ModePartie.HISTOIRE || vague != nextWaveNumber() || !ordres.keySet().equals(HEROS_SOLKAR.keySet())) {
            throw new IllegalArgumentException("Solkar exige un ordre par héros pour la prochaine vague");
        }
        return effectif().stream().map(m -> m.commander(ordres.get(m.etat().heros()))).toList();
    }

    public void terminerEscouade(int or, OffsetDateTime fin, List<MembreSolkar> bilan, SeuilSolkar resultat) {
        requireInProgress();
        escouade = List.copyOf(bilan);
        recrue = null;
        seuil = resultat;
        completeWave(or, fin);
        if (!castle.isDestroyed() && (seuil.ferme() || waveNumber >= SeuilSolkar.DERNIERE_VAGUE)) {
            status = seuil.ferme() ? GameStatus.MISSION_ACCOMPLIE : GameStatus.DEFEAT;
            endedAt = fin;
        }
    }

    public SeuilSolkar getSeuil() { return seuil; }

    public List<MembreSolkar> getEscouade() { return escouade; }

    public void choisirDifficulte(Difficulte choix) {
        if (mode != ModePartie.HISTOIRE || waveNumber != 0
                || (choix != Difficulte.FACILE && choix != Difficulte.NORMAL)) {
            throw new IllegalArgumentException("Difficulté indisponible au conseil de Solkar");
        }
        difficulte = choix;
    }

    public void choisirRecrue(String heros) {
        if (mode != ModePartie.HISTOIRE || recrue != null) {
            throw new IllegalArgumentException("La recrue se choisit au conseil de Solkar");
        }
        recrue = Recrue.nouvelle(profilSolkar(heros));
    }

    private ProfilHeros profilSolkar(String heros) {
        ProfilHeros profil = HEROS_SOLKAR.get(heros);
        if (profil == null) {
            throw new IllegalArgumentException("Héros indisponible à Solkar");
        }
        return profil;
    }

    public ProfilHeros preparerMission(String heros, int vague, boolean deployer) {
        requireInProgress();
        if (!escouade.isEmpty() || vague != nextWaveNumber() || !MapCatalog.DEFAULT_MAP_ID.equals(mapId)
                || (mode == ModePartie.SURVIE && waveNumber != 0)) {
            throw new IllegalArgumentException("Ordre incompatible avec la vague en préparation à Solkar");
        }
        if (recrue == null) {
            ProfilHeros profil = heros == null ? ProfilHeros.ZAHIR : profilSolkar(heros);
            recrue = Recrue.nouvelle(profil);
            if (difficulte == null) difficulte = Difficulte.NORMAL;
        }
        if (heros != null && !recrue.heros().equals(heros)) {
            throw new IllegalArgumentException("La recrue ne peut pas changer en cours de mission");
        }
        if (deployer && recrue.indisponibilite() != 0) {
            throw new IllegalArgumentException("La recrue est encore blessée");
        }
        return profilSolkar(recrue.heros());
    }

    public void terminerVagueMission(int or, OffsetDateTime fin, Recrue bilan) {
        // Un ancien client ayant créé une partie sans mode attend une mission d’une vague.
        boolean ancienPrototype = mode == ModePartie.SURVIE;
        mode = ModePartie.HISTOIRE;
        recrue = bilan;
        completeWave(or, fin);
        // Compatibilité avec les anciens clients sans ordres d’escouade.
        if (!castle.isDestroyed() && (ancienPrototype || waveNumber == 10)) {
            status = GameStatus.MISSION_ACCOMPLIE;
            endedAt = fin;
        }
    }

    public ProfilHeros profilRecrue() {
        return profilSolkar(recrue.heros());
    }

    public void memoriserBilan(List<String> scenes) { dernierBilan = List.copyOf(scenes); }
    public List<String> getDernierBilan() { return dernierBilan; }

    public boolean premiereReplique(String id) { return repliques.add(id); }
    public Set<String> getRepliques() { return Set.copyOf(repliques); }

    public Recrue getRecrue() { return recrue; }
    public Difficulte getDifficulte() { return difficulte; }

    /** Applique le bonus choisi. La réparation des tours agit sur la carte de la partie. */
    public void chooseBonus(BonusType bonus, GameMap map) {
        if (!awaitingBonusChoice) {
            throw new IllegalStateException("No bonus choice pending for game: " + id);
        }
        switch (bonus) {
            case GOLD_INJECTION -> gold += waveNumber * GOLD_INJECTION_PER_WAVE;
            case CASTLE_REPAIR -> castle.repair();
            case TOWER_REPAIR -> map.getTowers().forEach(Tower::repair);
        }
        awaitingBonusChoice = false;
    }

    /**
     * Options à proposer, vides sans palier en attente. Relues aussi au rechargement
     * de la page : sans elles, la fenêtre de choix rouvrait vide et bloquait la partie.
     */
    public List<BonusType> availableBonuses() {
        return awaitingBonusChoice ? List.of(BonusType.values()) : List.of();
    }

    public UUID getId() { return id; }
    public UUID getPlayerId() { return playerId; }
    public Castle getCastle() { return castle; }
    public String getMapId() { return mapId; }
    public ModePartie getMode() { return mode; }
    public long getSeed() { return seed; }
    public GameStatus getStatus() { return status; }
    public int getWaveNumber() { return waveNumber; }
    public int getGold() { return gold; }
    public int getGoldEarned() { return goldEarned; }
    public boolean isAwaitingBonusChoice() { return awaitingBonusChoice; }
    public OffsetDateTime getEndedAt() { return endedAt; }
}
