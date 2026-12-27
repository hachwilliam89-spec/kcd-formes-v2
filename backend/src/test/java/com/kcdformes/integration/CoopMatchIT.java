package com.kcdformes.integration;

import com.kcdformes.domain.port.out.PlayerPresence;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.messaging.converter.JacksonJsonMessageConverter;
import org.springframework.messaging.simp.stomp.StompFrameHandler;
import org.springframework.messaging.simp.stomp.StompHeaders;
import org.springframework.messaging.simp.stomp.StompSession;
import org.springframework.messaging.simp.stomp.StompSessionHandlerAdapter;
import org.springframework.web.socket.WebSocketHttpHeaders;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.messaging.WebSocketStompClient;

import java.lang.reflect.Type;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;
import java.util.function.Predicate;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Partie coop réelle : deux clients STOMP, lobby, boucle de jeu serveur et snapshots diffusés. */
class CoopMatchIT extends IntegrationTest {

    private static final long TIMEOUT_SECONDS = 10;

    @Autowired
    private PlayerPresence presence;

    private final WebSocketStompClient client = new WebSocketStompClient(new StandardWebSocketClient());

    CoopMatchIT() {
        client.setMessageConverter(new JacksonJsonMessageConverter());
    }

    @AfterEach
    void stopClient() {
        client.stop();
    }

    private StompSession connect(String token) throws Exception {
        StompHeaders headers = new StompHeaders();
        headers.add("Authorization", "Bearer " + token);
        return client.connectAsync("ws://localhost:" + port + "/ws", new WebSocketHttpHeaders(), headers,
                new StompSessionHandlerAdapter() { }).get(TIMEOUT_SECONDS, TimeUnit.SECONDS);
    }

    private BlockingQueue<Map<String, Object>> subscribe(StompSession session, String destination) {
        BlockingQueue<Map<String, Object>> received = new LinkedBlockingQueue<>();
        session.subscribe(destination, new StompFrameHandler() {
            @Override
            public Type getPayloadType(StompHeaders headers) {
                return Map.class;
            }

            @Override
            @SuppressWarnings("unchecked")
            public void handleFrame(StompHeaders headers, Object payload) {
                received.add((Map<String, Object>) payload);
            }
        });
        return received;
    }

    /** Attend le premier message qui remplit la condition ; les autres sont ignorés. */
    private Map<String, Object> await(BlockingQueue<Map<String, Object>> messages,
                                      Predicate<Map<String, Object>> condition) throws InterruptedException {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(TIMEOUT_SECONDS);
        while (true) {
            Map<String, Object> message = messages.poll(deadline - System.nanoTime(), TimeUnit.NANOSECONDS);
            assertThat(message).as("message attendu avant %d s", TIMEOUT_SECONDS).isNotNull();
            if (condition.test(message)) return message;
        }
    }

    /**
     * Envoie une action et la répète jusqu'à recevoir la réponse attendue : le serveur
     * traite les trames en parallèle, une réponse peut donc partir avant que
     * l'abonnement envoyé juste avant ne soit enregistré.
     */
    private Map<String, Object> sendUntil(Predicate<Map<String, Object>> expected,
                                          BlockingQueue<Map<String, Object>> replies,
                                          Runnable action) throws InterruptedException {
        for (int attempt = 0; attempt < TIMEOUT_SECONDS; attempt++) {
            action.run();
            Map<String, Object> reply = replies.poll(1, TimeUnit.SECONDS);
            while (reply != null) {
                if (expected.test(reply)) return reply;
                reply = replies.poll(1, TimeUnit.SECONDS);
            }
        }
        throw new AssertionError("Aucune réponse attendue reçue");
    }

    @Test
    @DisplayName("Token invalide : connexion STOMP refusée")
    void invalidToken_cannotConnect() {
        assertThatThrownBy(() -> connect("token-invalide")).isInstanceOf(Exception.class);
    }

    @Test
    @DisplayName("Deux joueurs : lobby, départ, puis tour de l'un visible chez l'autre avec l'or partagé débité")
    void twoPlayers_shareTheSameLiveBoard() throws Exception {
        StompSession host = connect(register().token());
        StompSession guest = connect(register().token());
        var hostLobby = subscribe(host, "/user/queue/match");
        var guestLobby = subscribe(guest, "/user/queue/match");

        Map<String, Object> created = sendUntil(m -> true, hostLobby,
                () -> host.send("/app/match/create", Map.of("mode", "COOP", "mapId", "desert")));
        Map<String, Object> joined = sendUntil(m -> true, guestLobby,
                () -> guest.send("/app/match/join", Map.of("code", created.get("code"))));
        assertThat((List<?>) joined.get("players")).hasSize(2);

        String matchId = (String) created.get("id");
        var lobbyStates = subscribe(host, "/topic/match/" + matchId);
        var guestBoard = subscribe(guest, "/topic/match/" + matchId + "/state");
        sendUntil(m -> Boolean.TRUE.equals(m.get("canStart")), lobbyStates, () -> {
            host.send("/app/match/" + matchId + "/ready", Map.of("ready", true));
            guest.send("/app/match/" + matchId + "/ready", Map.of("ready", true));
        });
        host.send("/app/match/" + matchId + "/start", Map.of());

        Map<String, Object> first = await(guestBoard, s -> !((List<?>) s.get("enemies")).isEmpty());
        assertThat(first).containsEntry("status", "RUNNING").containsEntry("gold", 250);

        var hostErrors = subscribe(host, "/user/queue/errors");
        Map<String, Object> refusal = sendUntil(m -> true, hostErrors,
                () -> host.send("/app/match/" + matchId + "/tower", Map.of("type", "ARCHER", "x", 5, "y", 3)));
        assertThat(refusal).containsEntry("error", "Impossible de construire sur le couloir des ennemis");

        host.send("/app/match/" + matchId + "/tower", Map.of("type", "ARCHER", "x", 5, "y", 5));
        Map<String, Object> withTower = await(guestBoard, s -> !((List<?>) s.get("towers")).isEmpty());
        assertThat(withTower).containsEntry("gold", 200);
        assertThat(((Number) withTower.get("tick")).longValue())
                .isGreaterThanOrEqualTo(((Number) first.get("tick")).longValue());
    }

    @Test
    @DisplayName("Le serveur sait qu'un joueur est connecté, puis qu'il a coupé sa connexion")
    void presence_followsTheConnection() throws Exception {
        Account account = register();
        UUID playerId = UUID.fromString(account.playerId());

        StompSession session = connect(account.token());
        awaitPresence(playerId, true);
        session.disconnect();
        awaitPresence(playerId, false);
    }

    private void awaitPresence(UUID playerId, boolean expected) throws InterruptedException {
        long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(TIMEOUT_SECONDS);
        while (presence.isConnected(playerId) != expected && System.nanoTime() < deadline) {
            Thread.sleep(20);
        }
        assertThat(presence.isConnected(playerId)).isEqualTo(expected);
    }
}
