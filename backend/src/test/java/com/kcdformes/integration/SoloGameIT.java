package com.kcdformes.integration;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;

import java.util.List;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

/** Parcours solo de bout en bout : HTTP, sécurité JWT, domaine, JPA et colonne jsonb. */
class SoloGameIT extends IntegrationTest {

    private static final Map<String, Object> ARCHER = Map.of("towerType", "ARCHER", "x", 5, "y", 5);

    private String createGame(Account account) {
        var response = call(HttpMethod.POST, "/games", account, Map.of("castleName", "Test", "mapId", "desert"));
        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        return (String) response.getBody().get("gameId");
    }

    @SuppressWarnings("unchecked")
    private List<Map<String, Object>> towersOf(Map<String, Object> game) {
        return (List<Map<String, Object>>) ((Map<String, Object>) game.get("map")).get("towers");
    }

    @Test
    @DisplayName("Sans token : 401")
    void withoutToken_isUnauthorized() {
        var response = call(HttpMethod.POST, "/games", null, Map.of("castleName", "Test"));

        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
    }

    @Test
    @DisplayName("Tour posée : or débité et tour relue depuis la base")
    void placedTower_isPersisted() {
        Account player = register();
        String gameId = createGame(player);

        var placed = call(HttpMethod.POST, "/games/" + gameId + "/towers", player, ARCHER);
        var reloaded = call(HttpMethod.GET, "/games/" + gameId, player, null).getBody();

        assertThat(placed.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(reloaded).containsEntry("gold", 200); // 250 au départ - 50 pour l'Archer
        assertThat(towersOf(reloaded)).singleElement().satisfies(tower ->
                assertThat(tower).containsEntry("id", placed.getBody().get("id")));
    }

    @Test
    @DisplayName("Pose refusée sur le chemin des ennemis : 400, or intact")
    void towerOnPath_isRejected() {
        Account player = register();
        String gameId = createGame(player);

        var refused = call(HttpMethod.POST, "/games/" + gameId + "/towers", player,
                Map.of("towerType", "ARCHER", "x", 5, "y", 3));
        var reloaded = call(HttpMethod.GET, "/games/" + gameId, player, null).getBody();

        assertThat(refused.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(reloaded).containsEntry("gold", 250);
        assertThat(towersOf(reloaded)).isEmpty();
    }

    @Test
    @DisplayName("La partie d'un autre joueur est introuvable")
    void otherPlayersGame_isNotAccessible() {
        String gameId = createGame(register());

        var response = call(HttpMethod.GET, "/games/" + gameId, register(), null);

        assertThat(response.getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(response.getBody()).doesNotContainKey("gameId");
    }

    @Test
    @DisplayName("Vague jouée : numéro de vague enregistré et meilleur score du compte mis à jour")
    void playedWave_updatesGameAndBestWave() {
        Account player = register();
        String gameId = createGame(player);
        call(HttpMethod.POST, "/games/" + gameId + "/towers", player, ARCHER);

        var wave = call(HttpMethod.POST, "/games/" + gameId + "/waves/start", player, null);
        var reloaded = call(HttpMethod.GET, "/games/" + gameId, player, null).getBody();

        assertThat(wave.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat((List<?>) wave.getBody().get("ticks")).isNotEmpty();
        assertThat(reloaded).containsEntry("waveNumber", 1)
                .containsEntry("castleHp", wave.getBody().get("castleHp"));
        assertThat(jdbc.queryForObject("SELECT best_wave FROM players WHERE username = ?",
                Integer.class, player.username())).isEqualTo(1);
    }
}
