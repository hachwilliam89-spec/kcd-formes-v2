package com.kcdformes.integration;

import com.kcdformes.application.usecase.GuestService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;

import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Jouer sans compte : ce qu'un invité peut faire, ce qui lui est fermé, et l'effacement de ses données. */
class GuestIT extends IntegrationTest {

    @Autowired
    private GuestService guestService;

    private Account openGuest() {
        var response = call(HttpMethod.POST, "/auth/guest", null, null);
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(response.getBody()).containsEntry("guest", true);
        return new Account((String) response.getBody().get("token"),
                (String) response.getBody().get("playerId"), (String) response.getBody().get("username"));
    }

    private String createGame(Account account) {
        return (String) call(HttpMethod.POST, "/games", account,
                Map.of("castleName", "Test", "mapId", "desert")).getBody().get("gameId");
    }

    private ResponseEntity<Map<String, Object>> playWave(Account account, String gameId) {
        return call(HttpMethod.POST, "/games/" + gameId + "/waves/start", account, null);
    }

    private Map<String, String> newAccount(String username) {
        return Map.of("username", username, "email", username + "@example.com", "password", "motdepasse-de-test");
    }

    private int rows(String table, Account account) {
        String column = table.equals("players") ? "id" : "player_id";
        return jdbc.queryForObject("SELECT count(*) FROM " + table + " WHERE " + column + " = ?",
                Integer.class, UUID.fromString(account.playerId()));
    }

    @Test
    @DisplayName("Un invité joue une vague, garde ses déblocages, mais reste hors des classements")
    @SuppressWarnings("unchecked")
    void guest_playsUnranked() {
        Account guest = openGuest();
        // Meilleur que tous les comptes de la base : il serait premier s'il était classé.
        jdbc.update("UPDATE players SET best_wave = 9999 WHERE id = ?", UUID.fromString(guest.playerId()));
        assertThat(playWave(guest, createGame(guest)).getStatusCode()).isEqualTo(HttpStatus.OK);
        jdbc.update("UPDATE player_map_score SET best_wave = 9999 WHERE player_id = ?",
                UUID.fromString(guest.playerId()));
        Account registered = register();
        playWave(registered, createGame(registered));

        assertThat(call(HttpMethod.GET, "/players/me", guest, null).getBody())
                .containsEntry("guest", true).containsEntry("bestWave", 9999);
        for (String scope : List.of("", "&mapId=desert")) {
            var board = call(HttpMethod.GET, "/leaderboard?limit=50" + scope, guest, null).getBody();
            assertThat(board.get("me")).isNull();
            assertThat(((Number) board.get("total")).intValue()).as("total affiché, sans les invités")
                    .isEqualTo(rankedAccounts(scope));
            assertThat((List<Map<String, Object>>) board.get("top")).isNotEmpty()
                    .noneMatch(entry -> guest.username().equals(entry.get("username")));
            jdbc.update("UPDATE players SET best_wave = 9998 WHERE id = ?", UUID.fromString(registered.playerId()));
            jdbc.update("UPDATE player_map_score SET best_wave = 9998 WHERE player_id = ?",
                    UUID.fromString(registered.playerId()));
            var mine = (Map<String, Object>) call(HttpMethod.GET, "/leaderboard?limit=50" + scope, registered, null)
                    .getBody().get("me");
            assertThat(mine).as("un invité ne fait perdre aucun rang").containsEntry("rank", 1);
        }
        jdbc.update("UPDATE players SET best_wave = 1 WHERE id = ?", UUID.fromString(registered.playerId()));
        jdbc.update("UPDATE player_map_score SET best_wave = 1 WHERE player_id = ?",
                UUID.fromString(registered.playerId()));
    }

    private int rankedAccounts(String scope) {
        return jdbc.queryForObject(scope.isEmpty()
                ? "SELECT count(*) FROM players WHERE NOT guest AND best_wave > 0"
                : "SELECT count(*) FROM player_map_score s JOIN players p ON p.id = s.player_id "
                        + "WHERE NOT p.guest AND s.map_id = 'desert' AND s.best_wave > 0", Integer.class);
    }

    @Test
    @DisplayName("Un invité ne voit pas la partie d'un autre joueur, et personne ne voit la sienne")
    void guest_gamesStayPrivate() {
        Account guest = openGuest();
        String registeredGame = createGame(register());
        String guestGame = createGame(guest);

        assertThat(call(HttpMethod.GET, "/games/" + registeredGame, guest, null).getStatusCode())
                .isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(playWave(guest, registeredGame).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.GET, "/games/" + guestGame, openGuest(), null).getStatusCode())
                .isEqualTo(HttpStatus.BAD_REQUEST);
    }

    @Test
    @DisplayName("Un invité n'a qu'une partie en base : la nouvelle remplace la précédente")
    void guest_keepsASingleGame() {
        Account guest = openGuest();
        String first = createGame(guest);
        String second = createGame(guest);

        assertThat(rows("games", guest)).isEqualTo(1);
        assertThat(rows("castles", guest)).isEqualTo(1);
        assertThat(call(HttpMethod.GET, "/games/" + first, guest, null).getStatusCode())
                .isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.GET, "/games/" + second, guest, null).getStatusCode()).isEqualTo(HttpStatus.OK);
    }

    @Test
    @DisplayName("Le temps réel (coop, versus, chat) est refusé à un invité")
    void guest_cannotOpenRealTimeConnection() {
        StompTestClient client = new StompTestClient(() -> port);
        try {
            String token = openGuest().token();
            assertThatThrownBy(() -> client.connect(token)).isInstanceOf(Exception.class);
        } finally {
            client.stop();
        }
    }

    @Test
    @DisplayName("Un invité crée un compte : même partie, même progression, puis connexion par mot de passe")
    void guest_becomesRegistered() {
        Account guest = openGuest();
        String gameId = createGame(guest);
        playWave(guest, gameId);
        String username = "it-" + UUID.randomUUID();

        var created = call(HttpMethod.POST, "/auth/guest/account", guest, newAccount(username));

        assertThat(created.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(created.getBody()).containsEntry("guest", false)
                .containsEntry("playerId", guest.playerId()).containsEntry("username", username);
        Account account = new Account((String) created.getBody().get("token"), guest.playerId(), username);
        assertThat(call(HttpMethod.GET, "/games/" + gameId, account, null).getBody()).containsEntry("waveNumber", 1);
        assertThat(call(HttpMethod.GET, "/leaderboard?mapId=desert", account, null).getBody().get("me")).isNotNull();
        assertThat(call(HttpMethod.POST, "/auth/login", null,
                Map.of("username", username, "password", "motdepasse-de-test")).getStatusCode())
                .isEqualTo(HttpStatus.OK);
    }

    @Test
    @DisplayName("Créer un compte d'invité exige un jeton, et un compte existant ne peut pas être réécrit")
    void accountCreation_isReservedToGuests() {
        Account registered = register();
        var other = newAccount("it-" + UUID.randomUUID());

        assertThat(call(HttpMethod.POST, "/auth/guest/account", null, other).getStatusCode())
                .isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(call(HttpMethod.POST, "/auth/guest/account", registered, other).getStatusCode())
                .isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.GET, "/players/me", registered, null).getBody())
                .containsEntry("username", registered.username());
    }

    @Test
    @DisplayName("On ne peut pas se connecter par mot de passe à un invité")
    void guest_hasNoPassword() {
        assertThat(call(HttpMethod.POST, "/auth/login", null,
                Map.of("username", openGuest().username(), "password", "motdepasse")).getStatusCode())
                .isEqualTo(HttpStatus.BAD_REQUEST);
    }

    @Test
    @DisplayName("Un invité périmé est effacé avec ses parties ; les comptes et les invités récents restent")
    void expiredGuest_isDeletedWithItsData() {
        Account expired = openGuest();
        Account recent = openGuest();
        Account registered = register();
        for (Account account : List.of(expired, recent, registered)) playWave(account, createGame(account));
        for (Account account : List.of(expired, registered)) {
            jdbc.update("UPDATE players SET created_at = now() - interval '3 days' WHERE id = ?",
                    UUID.fromString(account.playerId()));
        }

        guestService.deleteExpired(Instant.now());

        for (String table : List.of("players", "games", "castles", "player_map_score")) {
            assertThat(rows(table, expired)).as(table).isZero();
            assertThat(rows(table, recent)).as(table).isEqualTo(1);
            assertThat(rows(table, registered)).as(table).isEqualTo(1);
        }
    }
}
