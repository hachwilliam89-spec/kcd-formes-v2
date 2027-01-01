package com.kcdformes.infrastructure.ws;

import com.kcdformes.domain.port.out.MatchRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.simp.SimpMessageHeaderAccessor;
import org.springframework.messaging.simp.SimpMessageType;
import org.springframework.messaging.support.ChannelInterceptor;
import org.springframework.stereotype.Component;

import java.security.Principal;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Droits d'un joueur connecté sur les destinations STOMP. Sans ce contrôle, le broker
 * simple accepte tout : des abonnements génériques (/topic/**) et des messages publiés
 * par un client sur /topic ou /user, que les autres croiraient venir du serveur.
 *
 * Tout ce qui n'est pas prévu est refusé. Une trame refusée est ignorée au lieu de
 * fermer la connexion : un client qui se réabonne à un match effacé entre-temps
 * (redémarrage du serveur) bouclerait sinon en reconnexions.
 */
@Component
public class StompAccessChannelInterceptor implements ChannelInterceptor {

    private static final Logger log = LoggerFactory.getLogger(StompAccessChannelInterceptor.class);

    private static final String COMMAND_PREFIX = "/app/";
    private static final Set<String> PRIVATE_QUEUES = Set.of("/user/queue/match", "/user/queue/errors");

    private static final String UUID_FORMAT = "[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}";
    private static final Pattern MATCH_TOPIC = Pattern.compile(
            "/topic/match/(?<match>" + UUID_FORMAT + ")(?:/state|/chat|/player/(?<player>" + UUID_FORMAT + "))?");

    private final MatchRepository matchRepository;

    public StompAccessChannelInterceptor(MatchRepository matchRepository) {
        this.matchRepository = matchRepository;
    }

    @Override
    public Message<?> preSend(Message<?> message, MessageChannel channel) {
        SimpMessageType type = SimpMessageHeaderAccessor.getMessageType(message.getHeaders());
        if (type != SimpMessageType.SUBSCRIBE && type != SimpMessageType.MESSAGE) {
            return message;
        }

        Principal player = SimpMessageHeaderAccessor.getUser(message.getHeaders());
        String destination = SimpMessageHeaderAccessor.getDestination(message.getHeaders());
        if (player != null && destination != null && isAllowed(type, destination, player)) {
            return message;
        }
        // La destination vient du client : elle n'est pas recopiée dans les journaux.
        log.warn("Trame STOMP {} refusée pour le joueur {}", type, player == null ? "anonyme" : player.getName());
        return null;
    }

    private boolean isAllowed(SimpMessageType type, String destination, Principal player) {
        if (type == SimpMessageType.MESSAGE) {
            return destination.startsWith(COMMAND_PREFIX);
        }
        return PRIVATE_QUEUES.contains(destination) || canFollowMatch(destination, player);
    }

    /** Membres du match uniquement ; en versus, la vue complète d'un plateau est réservée à son joueur. */
    private boolean canFollowMatch(String destination, Principal player) {
        Matcher topic = MATCH_TOPIC.matcher(destination);
        if (!topic.matches()) {
            return false;
        }
        UUID playerId = UUID.fromString(player.getName());
        String viewOwner = topic.group("player");
        if (viewOwner != null && !playerId.equals(UUID.fromString(viewOwner))) {
            return false;
        }
        return matchRepository.findById(UUID.fromString(topic.group("match")))
                .flatMap(match -> match.findPlayer(playerId))
                .isPresent();
    }
}
