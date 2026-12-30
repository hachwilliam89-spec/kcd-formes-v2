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

    @Test
    @DisplayName("Une partie Histoire créée à Solkar reste hors des vagues de Survie")
    void creerPartieHistoire() {
        Account joueur = register();
        var creation = call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "Solkar", "mapId", "desert", "mode", "HISTOIRE"));

        assertThat(creation.getStatusCode()).isEqualTo(HttpStatus.CREATED);
        assertThat(creation.getBody()).containsEntry("mode", "HISTOIRE")
                .containsEntry("toursDisponibles", List.of("ARCHER", "MAGE", "CATAPULT"));
        String partie = "/games/" + creation.getBody().get("gameId");
        assertThat(call(HttpMethod.GET, partie, joueur, null).getBody()).containsEntry("mode", "HISTOIRE");
        assertThat(call(HttpMethod.POST, partie + "/waves/start", joueur, null)
                .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.POST, partie + "/campagne/mission", register(),
                Map.of("ordre", "RESTER_AU_PALAIS")).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.GET, partie, joueur, null).getBody()).containsEntry("waveNumber", 0);
        assertThat(call(HttpMethod.POST, partie + "/campagne/mission", joueur,
                Map.of("ordre", "RESTER_AU_PALAIS")).getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(jdbc.queryForObject("SELECT best_wave FROM players WHERE username = ?",
                Integer.class, joueur.username())).isZero();
    }

    @Test
    @DisplayName("La Survie reste le mode par défaut et l’Histoire commence uniquement à Solkar")
    void limiterHistoireASolkar() {
        Account joueur = register();
        assertThat(call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "La Fourche", "mapId", "fourche", "mode", "HISTOIRE"))
                .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "La Fourche", "mapId", "fourche")).getBody())
                .containsEntry("mode", "SURVIE");
    }

    @Test
    @DisplayName("Le propriétaire peut déployer Nayla à Solkar après le refus d’un héros inconnu")
    void deployerNayla() {
        Account joueur = register();
        String mission = "/games/" + createGame(joueur) + "/campagne/mission";
        var ordre = Map.of("ordre", "DEPLOYER", "heros", "nayla");
        assertThat(call(HttpMethod.POST, mission, register(), ordre).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.POST, mission, joueur, Map.of("ordre", "DEPLOYER", "heros", "inconnu"))
                .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        var reponse = call(HttpMethod.POST, mission, joueur, ordre);
        assertThat(reponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        var ticks = (List<?>) reponse.getBody().get("heros");
        assertThat(((Map<?, ?>) ticks.getFirst()).get("heros")).isEqualTo("nayla");
    }

    @Test
    @DisplayName("Seul le propriétaire peut déployer Idriss et reçoit son journal de combat")
    void deployerIdriss() {
        Account joueur = register();
        String partie = "/games/" + createGame(joueur);
        String mission = partie + "/campagne/mission";
        var ordre = Map.of("ordre", "DEPLOYER", "heros", "idriss");

        assertThat(call(HttpMethod.POST, mission, register(), ordre).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.GET, partie, joueur, null).getBody()).containsEntry("waveNumber", 0);

        var reponse = call(HttpMethod.POST, mission, joueur, ordre);
        assertThat(reponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        var ticks = (List<?>) ((Map<?, ?>) reponse.getBody().get("vague")).get("ticks");
        var journal = (List<?>) reponse.getBody().get("heros");
        assertThat(journal).isNotEmpty().hasSize(ticks.size());
        assertThat(journal).allSatisfy(tick -> assertThat(((Map<?, ?>) tick).get("heros")).isEqualTo("idriss"));
        var premierTick = (Map<?, ?>) journal.getFirst();
        assertThat(premierTick.get("pv")).isEqualTo(premierTick.get("pvMax"));
        assertThat(journal).anySatisfy(tick -> assertThat(((Map<?, ?>) tick).get("impact")).isNotNull());
    }

    @Test
    @DisplayName("Idriss peut rester au palais sans apparaître dans le journal de combat")
    void garderIdrissAuPalais() {
        Account joueur = register();
        String mission = "/games/" + createGame(joueur) + "/campagne/mission";

        var reponse = call(HttpMethod.POST, mission, joueur,
                Map.of("ordre", "RESTER_AU_PALAIS", "heros", "idriss"));

        assertThat(reponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat((List<?>) reponse.getBody().get("heros")).isEmpty();
        assertThat((List<?>) ((Map<?, ?>) reponse.getBody().get("vague")).get("ticks")).isNotEmpty();
    }

    @Test
    @DisplayName("Seul le propriétaire peut donner un ordre et la mission ne compte pas en survie")
    void missionSolkar() {
        Account joueur = register();
        String partie = "/games/" + createGame(joueur);
        String mission = partie + "/campagne/mission";
        var ordre = Map.of("ordre", "DEPLOYER");
        assertThat(call(HttpMethod.POST, mission, register(), ordre).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.POST, mission, joueur, Map.of()).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);

        var reponse = call(HttpMethod.POST, mission, joueur, ordre);
        assertThat(reponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        var ticks = (List<?>) ((Map<?, ?>) reponse.getBody().get("vague")).get("ticks");
        var heros = (List<?>) reponse.getBody().get("heros");
        assertThat(heros).isNotEmpty().hasSize(ticks.size());
        assertThat(((Map<?, ?>) heros.getFirst()).get("heros")).isEqualTo("zahir");
        var etat = call(HttpMethod.GET, partie, joueur, null).getBody();
        assertThat(reponse.getBody().get("partie")).isEqualTo(etat);
        assertThat(etat)
                .containsEntry("waveNumber", 1).containsEntry("status", "MISSION_ACCOMPLIE");
        assertThat(jdbc.queryForObject("SELECT best_wave FROM players WHERE username = ?",
                Integer.class, joueur.username())).isZero();
        assertThat(call(HttpMethod.POST, mission, joueur, ordre).getStatusCode().is4xxClientError()).isTrue();
        assertThat(call(HttpMethod.POST, partie + "/waves/start", joueur, null)
                .getStatusCode().is4xxClientError()).isTrue();
    }
}
