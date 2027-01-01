package com.kcdformes.integration;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
import org.springframework.messaging.simp.stomp.StompSession;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.handler.TextWebSocketHandler;

import java.util.Map;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;

/** Un joueur extérieur, ou l'adversaire, ne peut ni lire ni falsifier les messages d'un match. */
class MatchSecurityIT extends IntegrationTest {

    /** Délai laissé à un message interdit pour arriver, s'il n'était pas bloqué. */
    private static final long LEAK_DELAY_MS = 600;

    private final StompTestClient client = new StompTestClient(() -> port);

    private Account hostAccount;
    private Account guestAccount;
    private StompSession host;
    private StompSession guest;
    private StompSession intruder;

    @BeforeEach
    void connectPlayers() throws Exception {
        hostAccount = register();
        guestAccount = register();
        host = client.connect(hostAccount.token());
        guest = client.connect(guestAccount.token());
        intruder = client.connect(register().token());
    }

    @AfterEach
    void stopClient() {
        client.stop();
    }

    private String createMatch(String mode) throws InterruptedException {
        var hostLobby = client.subscribe(host, "/user/queue/match");
        var guestLobby = client.subscribe(guest, "/user/queue/match");
        Map<String, Object> created = client.sendUntil(m -> true, hostLobby,
                () -> host.send("/app/match/create", Map.of("mode", mode, "mapId", "desert")));
        client.sendUntil(m -> true, guestLobby,
                () -> guest.send("/app/match/join", Map.of("code", created.get("code"))));
        return (String) created.get("id");
    }

    private void start(String matchId) throws InterruptedException {
        var lobby = client.subscribe(host, "/topic/match/" + matchId);
        client.sendUntil(m -> Boolean.TRUE.equals(m.get("canStart")), lobby, () -> {
            host.send("/app/match/" + matchId + "/ready", Map.of("ready", true));
            guest.send("/app/match/" + matchId + "/ready", Map.of("ready", true));
        });
        host.send("/app/match/" + matchId + "/start", Map.of());
    }

    private void chatUntilReceived(String matchId, BlockingQueue<Map<String, Object>> chat) throws InterruptedException {
        client.sendUntil(m -> "bonjour".equals(m.get("text")), chat,
                () -> guest.send("/app/match/" + matchId + "/chat", Map.of("text", "bonjour")));
    }

    private void assertNothingReceived(BlockingQueue<Map<String, Object>> messages) throws InterruptedException {
        assertThat(messages.poll(LEAK_DELAY_MS, TimeUnit.MILLISECONDS)).isNull();
    }

    @ParameterizedTest
    @ValueSource(strings = {"/topic/**", "/topic/match/*/chat", "/topic/match/{id}/chat"})
    @DisplayName("Un joueur extérieur au match ne reçoit pas le chat, même avec une destination générique")
    void outsider_cannotReadTheChat(String destination) throws Exception {
        String matchId = createMatch("COOP");
        var spied = client.subscribe(intruder, destination.replace("{id}", matchId));
        var chat = client.subscribe(host, "/topic/match/" + matchId + "/chat");

        chatUntilReceived(matchId, chat);

        assertNothingReceived(spied);
    }

    @Test
    @DisplayName("Un joueur extérieur ne peut pas lire les réponses privées d'un autre joueur")
    void outsider_cannotReadPrivateQueues() throws Exception {
        var spied = client.subscribe(intruder, "/queue/**");

        createMatch("COOP");

        assertNothingReceived(spied);
    }

    @Test
    @DisplayName("Un client ne peut pas publier lui-même un message du serveur, ni écrire à un autre joueur")
    void client_cannotForgeServerMessages() throws Exception {
        String matchId = createMatch("COOP");
        var chat = client.subscribe(host, "/topic/match/" + matchId + "/chat");
        var errors = client.subscribe(host, "/user/queue/errors");
        chatUntilReceived(matchId, chat);
        chat.clear();

        Map<String, String> forged = Map.of("senderId", guestAccount.playerId(), "text", "message falsifié");
        intruder.send("/topic/match/" + matchId + "/chat", forged);
        guest.send("/topic/match/" + matchId + "/chat", forged);
        intruder.send("/user/" + hostAccount.playerId() + "/queue/errors", Map.of("error", "faux refus"));

        Map<String, Object> received = chat.poll(LEAK_DELAY_MS, TimeUnit.MILLISECONDS);
        while (received != null) {
            assertThat(received.get("text")).isEqualTo("bonjour");
            received = chat.poll(LEAK_DELAY_MS, TimeUnit.MILLISECONDS);
        }
        assertThat(errors).isEmpty();
    }

    @Test
    @DisplayName("Versus : chacun reçoit sa vue privée, jamais celle de l'adversaire")
    void versus_privateViewStaysPrivate() throws Exception {
        String matchId = createMatch("VERSUS");
        String players = "/topic/match/" + matchId + "/player/";
        var hostView = client.subscribe(host, players + hostAccount.playerId());
        var spied = client.subscribe(guest, players + hostAccount.playerId());

        start(matchId);

        client.await(hostView, m -> true);
        assertNothingReceived(spied);
    }

    @Test
    @DisplayName("Après une coupure, un joueur se réabonne et retrouve sa partie")
    void member_resubscribesAfterReconnecting() throws Exception {
        String matchId = createMatch("COOP");
        start(matchId);
        host.disconnect();

        StompSession reconnected = client.connect(hostAccount.token());
        var board = client.subscribe(reconnected, "/topic/match/" + matchId + "/state");

        assertThat(client.await(board, m -> true)).containsEntry("status", "RUNNING");
    }

    @Test
    @DisplayName("La trame STOMP, équivalente à CONNECT, exige aussi un token")
    void stompFrame_requiresAToken() throws Exception {
        BlockingQueue<String> frames = new LinkedBlockingQueue<>();
        WebSocketSession raw = new StandardWebSocketClient().execute(new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) {
                frames.add(message.getPayload());
            }
        }, client.url()).get(10, TimeUnit.SECONDS);

        raw.sendMessage(new TextMessage("STOMP\naccept-version:1.2\nhost:localhost\n\n\0"));

        assertThat(frames.poll(10, TimeUnit.SECONDS)).startsWith("ERROR");
        raw.close();
    }
}
