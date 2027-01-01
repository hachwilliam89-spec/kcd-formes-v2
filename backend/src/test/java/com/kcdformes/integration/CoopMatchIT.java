package com.kcdformes.integration;

import com.kcdformes.domain.port.out.PlayerPresence;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.messaging.simp.stomp.StompSession;

import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.TimeUnit;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Partie coop réelle : deux clients STOMP, lobby, boucle de jeu serveur et snapshots diffusés. */
class CoopMatchIT extends IntegrationTest {

    private static final long TIMEOUT_SECONDS = 10;

    @Autowired
    private PlayerPresence presence;

    private final StompTestClient client = new StompTestClient(() -> port);

    @AfterEach
    void stopClient() {
        client.stop();
    }

    @Test
    @DisplayName("Token invalide : connexion STOMP refusée")
    void invalidToken_cannotConnect() {
        assertThatThrownBy(() -> client.connect("token-invalide")).isInstanceOf(Exception.class);
    }

    @Test
    @DisplayName("Deux joueurs : lobby, départ, puis tour de l'un visible chez l'autre avec l'or partagé débité")
    void twoPlayers_shareTheSameLiveBoard() throws Exception {
        StompSession host = client.connect(register().token());
        StompSession guest = client.connect(register().token());
        var hostLobby = client.subscribe(host, "/user/queue/match");
        var guestLobby = client.subscribe(guest, "/user/queue/match");

        Map<String, Object> created = client.sendUntil(m -> true, hostLobby,
                () -> host.send("/app/match/create", Map.of("mode", "COOP", "mapId", "desert")));
        Map<String, Object> joined = client.sendUntil(m -> true, guestLobby,
                () -> guest.send("/app/match/join", Map.of("code", created.get("code"))));
        assertThat((List<?>) joined.get("players")).hasSize(2);

        String matchId = (String) created.get("id");
        var lobbyStates = client.subscribe(host, "/topic/match/" + matchId);
        var guestBoard = client.subscribe(guest, "/topic/match/" + matchId + "/state");
        client.sendUntil(m -> Boolean.TRUE.equals(m.get("canStart")), lobbyStates, () -> {
            host.send("/app/match/" + matchId + "/ready", Map.of("ready", true));
            guest.send("/app/match/" + matchId + "/ready", Map.of("ready", true));
        });
        host.send("/app/match/" + matchId + "/start", Map.of());

        Map<String, Object> first = client.await(guestBoard, s -> !((List<?>) s.get("enemies")).isEmpty());
        assertThat(first).containsEntry("status", "RUNNING").containsEntry("gold", 250);

        var hostErrors = client.subscribe(host, "/user/queue/errors");
        Map<String, Object> refusal = client.sendUntil(m -> true, hostErrors,
                () -> host.send("/app/match/" + matchId + "/tower", Map.of("type", "ARCHER", "x", 5, "y", 3)));
        assertThat(refusal).containsEntry("error", "Impossible de construire sur le couloir des ennemis");

        host.send("/app/match/" + matchId + "/tower", Map.of("type", "ARCHER", "x", 5, "y", 5));
        Map<String, Object> withTower = client.await(guestBoard, s -> !((List<?>) s.get("towers")).isEmpty());
        assertThat(withTower).containsEntry("gold", 200);
        assertThat(((Number) withTower.get("tick")).longValue())
                .isGreaterThanOrEqualTo(((Number) first.get("tick")).longValue());
    }

    @Test
    @DisplayName("Le serveur sait qu'un joueur est connecté, puis qu'il a coupé sa connexion")
    void presence_followsTheConnection() throws Exception {
        Account account = register();
        UUID playerId = UUID.fromString(account.playerId());

        StompSession session = client.connect(account.token());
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
