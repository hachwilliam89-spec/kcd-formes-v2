package com.kcdformes.application.usecase;

import com.kcdformes.domain.model.match.Match;
import com.kcdformes.domain.port.out.MatchRepository;
import com.kcdformes.domain.port.out.PlayerPresence;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.time.Instant;

/**
 * Efface les matchs que tous leurs joueurs ont abandonnés sans envoyer « leave »
 * (onglet fermé, coupure réseau). Sans cela, ils resteraient en mémoire, et
 * continueraient d'être simulés, jusqu'au redémarrage du serveur.
 */
@Service
public class AbandonedMatchService {

    // Laisse le temps de revenir après une coupure ou un téléphone mis en veille.
    static final Duration GRACE_PERIOD = Duration.ofMinutes(5);

    private final MatchRepository matchRepository;
    private final PlayerPresence presence;

    public AbandonedMatchService(MatchRepository matchRepository, PlayerPresence presence) {
        this.matchRepository = matchRepository;
        this.presence = presence;
    }

    public void deleteAbandoned(Instant now) {
        for (Match match : matchRepository.findAll()) {
            boolean anyoneConnected = match.getPlayers().stream()
                    .anyMatch(player -> presence.isConnected(player.getPlayerId()));
            match.recordPresence(anyoneConnected, now);
            if (match.isDesertedFor(GRACE_PERIOD, now)) {
                matchRepository.delete(match.getId());
            }
        }
    }
}
