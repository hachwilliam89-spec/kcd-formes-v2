package com.kcdformes.application.usecase;

import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.model.match.Match;
import com.kcdformes.domain.model.match.MatchCommand;
import com.kcdformes.domain.model.match.MatchMode;
import com.kcdformes.domain.model.match.MatchPlayer;
import com.kcdformes.domain.model.match.MatchStatus;
import com.kcdformes.domain.port.out.MatchBroadcaster;
import com.kcdformes.domain.port.out.MatchRepository;
import com.kcdformes.domain.service.MatchEngine;
import org.springframework.stereotype.Service;

import java.security.SecureRandom;
import java.util.UUID;

/**
 * Orchestration du lobby multijoueur (Jalon 2, voir docs/MULTIPLAYER.md). Ne
 * contient pas les règles fines (elles sont dans l'agrégat Match) : coordonne
 * dépôt en mémoire + diffusion temps réel après chaque mutation.
 */
@Service
public class MatchService {

    // Alphabet sans caractères ambigus (pas de O/0, I/1) pour un code lisible.
    private static final String CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final int CODE_LENGTH = 4;
    private static final SecureRandom RANDOM = new SecureRandom();

    private final MatchRepository matchRepository;
    private final MatchBroadcaster broadcaster;
    private final MatchEngine matchEngine;

    public MatchService(MatchRepository matchRepository, MatchBroadcaster broadcaster,
                        MatchEngine matchEngine) {
        this.matchRepository = matchRepository;
        this.broadcaster = broadcaster;
        this.matchEngine = matchEngine;
    }

    /** Crée un match en LOBBY avec l'hôte comme premier joueur. */
    public Match createMatch(UUID hostId, String username, MatchMode mode, String mapId) {
        Match match = new Match(UUID.randomUUID(), generateUniqueCode(), mode);
        match.setMapId(MapCatalog.normalize(mapId));
        match.addPlayer(new MatchPlayer(hostId, username));
        matchRepository.save(match);
        broadcaster.broadcastState(match);
        return match;
    }

    /** Rejoint un match via son code court. */
    public Match join(String code, UUID playerId, String username) {
        Match match = matchRepository.findByCode(code.trim().toUpperCase())
                .orElseThrow(() -> new IllegalArgumentException("Aucun match pour le code : " + code));
        match.addPlayer(new MatchPlayer(playerId, username));
        matchRepository.save(match);
        broadcaster.broadcastState(match);
        return match;
    }

    public Match setReady(UUID matchId, UUID playerId, boolean ready) {
        Match match = requireMatch(matchId);
        match.setReady(playerId, ready);
        matchRepository.save(match);
        broadcaster.broadcastState(match);
        return match;
    }

    /** Démarre la partie : exige que tout le monde soit prêt, initialise l'état
     *  de jeu live puis passe le match en RUNNING (la boucle de tick prend le relais). */
    public Match startGame(UUID matchId, UUID playerId) {
        Match match = requireMatch(matchId);
        if (match.findPlayer(playerId).isEmpty()) {
            throw new IllegalArgumentException("Joueur non membre de ce match");
        }
        if (!match.canStart()) {
            throw new IllegalStateException("Tous les joueurs doivent être prêts (et le lobby plein)");
        }
        if (match.getMode() == MatchMode.VERSUS) {
            // Versus : un board indépendant par joueur (même carte, économies séparées).
            for (MatchPlayer p : match.getPlayers()) {
                match.setPlayerState(p.getPlayerId(), matchEngine.start(MapCatalog.buildMap(match.getMapId())));
            }
        } else {
            match.setGameState(matchEngine.start(MapCatalog.buildMap(match.getMapId())));
        }
        match.setStatus(MatchStatus.RUNNING);
        matchRepository.save(match);
        broadcaster.broadcastState(match); // signale aux clients que la partie démarre
        return match;
    }

    /** Demande la pose d'une tour, appliquée au prochain tick (voir MatchCommandService). */
    public void placeTower(UUID matchId, UUID playerId, String towerType, int x, int y) {
        submit(matchId, new MatchCommand.PlaceTower(playerId, towerType, x, y));
    }

    /** Demande l'envoi d'un ennemi à l'adversaire (versus), appliqué au prochain tick. */
    public void sendCreep(UUID matchId, UUID playerId, String enemyType) {
        submit(matchId, new MatchCommand.SendCreep(playerId, enemyType));
    }

    /** Demande l'application d'un bonus gagné, au prochain tick. */
    public void chooseBonus(UUID matchId, UUID playerId, String bonusType) {
        submit(matchId, new MatchCommand.ChooseBonus(playerId, bonusType));
    }

    private void submit(UUID matchId, MatchCommand command) {
        Match match = requireMatch(matchId);
        if (match.getStatus() != MatchStatus.RUNNING) {
            throw new IllegalStateException("La partie n'est pas en cours");
        }
        if (match.findPlayer(command.playerId()).isEmpty()) {
            throw new IllegalArgumentException("Joueur non membre de ce match");
        }
        match.submit(command);
    }

    /** Chat de match : rediffuse le message aux joueurs (membres uniquement, texte borné). */
    public void sendChat(UUID matchId, UUID playerId, String username, String text) {
        Match match = requireMatch(matchId);
        if (match.findPlayer(playerId).isEmpty()) {
            throw new IllegalArgumentException("Joueur non membre de ce match");
        }
        if (text == null) return;
        String clean = text.strip();
        if (clean.isEmpty()) return;
        if (clean.length() > 300) clean = clean.substring(0, 300);
        broadcaster.broadcastChat(match, playerId.toString(), username, clean);
    }

    /** Un joueur quitte : match supprimé s'il devient vide, sinon diffusé. */
    public void leave(UUID matchId, UUID playerId) {
        matchRepository.findById(matchId).ifPresent(match -> {
            match.removePlayer(playerId);
            if (match.isEmpty()) {
                matchRepository.delete(matchId);
            } else {
                matchRepository.save(match);
                broadcaster.broadcastState(match);
            }
        });
    }

    private Match requireMatch(UUID matchId) {
        return matchRepository.findById(matchId)
                .orElseThrow(() -> new IllegalArgumentException("Match introuvable : " + matchId));
    }

    private String generateUniqueCode() {
        String code;
        do {
            StringBuilder sb = new StringBuilder(CODE_LENGTH);
            for (int i = 0; i < CODE_LENGTH; i++) {
                sb.append(CODE_ALPHABET.charAt(RANDOM.nextInt(CODE_ALPHABET.length())));
            }
            code = sb.toString();
        } while (matchRepository.findByCode(code).isPresent());
        return code;
    }
}
