package com.kcdformes.integration;

import com.kcdformes.domain.model.TowerType;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;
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

    @Test
    @DisplayName("Reprise privée de Solkar, ordre unique et conservation de la recrue après reconnexion")
    @SuppressWarnings("unchecked")
    void reprendreSolkar() {
        Account joueur = register();
        var creation = call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "Solkar", "mode", "HISTOIRE", "heros", "nayla")).getBody();
        String partie = "/games/" + creation.get("gameId");
        String mission = partie + "/campagne/mission";
        var ordre = Map.of("ordre", "DEPLOYER", "heros", "nayla", "vague", 1);
        assertThat(call(HttpMethod.POST, mission, joueur, ordre).getStatusCode()).isEqualTo(HttpStatus.OK);
        var etat = call(HttpMethod.GET, partie, joueur, null).getBody();
        assertThat(etat).containsEntry("status", "IN_PROGRESS").containsEntry("difficulte", "NORMAL");
        var recrue = (Map<String, Object>) etat.get("recrue");
        assertThat(recrue).containsEntry("heros", "nayla").containsEntry("xp", 1).containsKey("progression");
        assertThat(recrue.get("progression")).isNotNull();
        assertThat(etat.get("positionHeros")).isNotNull();
        assertThat(call(HttpMethod.POST, mission, joueur,
                Map.of("ordre", "DEPLOYER", "heros", "zahir", "vague", 2)).getStatusCode())
                .isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.POST, mission, joueur, ordre).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.GET, "/games/solkar", null, null).getStatusCode()).isEqualTo(HttpStatus.UNAUTHORIZED);
        assertThat(call(HttpMethod.GET, "/games/solkar", register(), null).getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);
        assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).isEqualTo(etat);
        assertThat(call(HttpMethod.POST, mission, joueur,
                Map.of("ordre", "DEPLOYER", "heros", "nayla", "vague", 2)).getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(call(HttpMethod.GET, partie, joueur, null).getBody()).containsEntry("waveNumber", 2);
    }

    @Test
    @DisplayName("Une chute en quatrième vague persiste trois bilans, même si le client répète son ordre")
    @SuppressWarnings("unchecked")
    void convalescenceSolkar() {
        Account joueur = register();
        var creation = call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "Solkar", "mode", "HISTOIRE", "heros", "zahir")).getBody();
        String id = (String) creation.get("gameId");
        String partie = "/games/" + id;
        String mission = partie + "/campagne/mission";
        // Préparer une sortie à un PV et à portée de la première riposte, avant les tirs des tours.
        jdbc.update("""
                UPDATE games SET wave_number = 3, seed = 6, gold = 4000,
                  recrue = recrue || '{"pv":1,"xp":3,"progression":1.0}'::jsonb WHERE id = ?::uuid
                """, id);
        for (int x = 5; x <= 14; x++) {
            for (int y : List.of(5, 6, 10, 11)) {
                assertThat(call(HttpMethod.POST, partie + "/towers", joueur,
                        Map.of("towerType", "ARCHER", "x", x, "y", y)).getStatusCode()).isEqualTo(HttpStatus.CREATED);
            }
        }
        var chute = call(HttpMethod.POST, mission, joueur, Map.of("ordre", "DEPLOYER", "vague", 4));
        assertThat(chute.getStatusCode()).isEqualTo(HttpStatus.OK);
        var alertes = (List<Map<String, Object>>) chute.getBody().get("dialogues");
        assertThat(alertes).extracting(ligne -> ligne.get("id")).contains("risque_zahir", "chute_zahir");
        for (int vague = 5; vague <= 7; vague++) {
            var etat = call(HttpMethod.GET, "/games/solkar", joueur, null).getBody();
            var recrue = (Map<String, Object>) etat.get("recrue");
            assertThat(recrue).containsEntry("indisponibilite", 8 - vague).containsEntry("xp", 3);
            assertThat(call(HttpMethod.POST, mission, joueur, Map.of("ordre", "DEPLOYER", "vague", vague))
                    .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
            var repos = Map.of("ordre", "RESTER_AU_PALAIS", "vague", vague);
            var resultat = call(HttpMethod.POST, mission, joueur, repos);
            assertThat(resultat.getStatusCode()).isEqualTo(HttpStatus.OK);
            var dialogues = (List<Map<String, Object>>) resultat.getBody().get("dialogues");
            assertThat(dialogues).extracting(ligne -> ligne.get("id")).doesNotContain("palais_zahir");
            if (vague == 7) {
                assertThat(dialogues).extracting(ligne -> ligne.get("id")).contains("retour_zahir", "bilan_7");
            }
            var bilan = call(HttpMethod.GET, partie, joueur, null).getBody();
            assertThat(bilan).containsEntry("awaitingBonusChoice", false);
            if (vague == 5) {
                assertThat(bilan).containsEntry("dernierBilan", List.of("civiere_zahir", "bilan_5"));
            } else if (vague == 6) {
                assertThat(bilan).containsEntry("dernierBilan", List.of());
            }
            assertThat(call(HttpMethod.POST, mission, joueur, repos).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
            assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).isEqualTo(bilan);
        }
        var retour = (Map<String, Object>) call(HttpMethod.GET, partie, joueur, null).getBody().get("recrue");
        assertThat(retour).containsEntry("pv", 84).containsEntry("xp", 3).containsEntry("indisponibilite", 0);
        assertThat(retour.get("progression")).isNull();
        assertThat(call(HttpMethod.POST, mission, joueur, Map.of("ordre", "DEPLOYER", "vague", 8))
                .getStatusCode()).isEqualTo(HttpStatus.OK);
    }

    @Test
    @DisplayName("Les répliques de Solkar suivent les bilans et un ordre ne se répète pas après reprise")
    @SuppressWarnings("unchecked")
    void dialoguesSolkar() {
        Account joueur = register();
        var creation = call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "Solkar", "mode", "HISTOIRE", "heros", "nayla")).getBody();
        String mission = "/games/" + creation.get("gameId") + "/campagne/mission";
        var premier = call(HttpMethod.POST, mission, joueur, Map.of("ordre", "RESTER_AU_PALAIS", "vague", 1));
        assertThat(premier.getBody()).containsKey("dialogues");
        var lignes = (List<Map<String, Object>>) premier.getBody().get("dialogues");
        assertThat(lignes).extracting(ligne -> ligne.get("id")).containsExactly("palais_nayla", "palais_touche", "bilan_1");
        assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).containsEntry("waveNumber", 1);
        var second = call(HttpMethod.POST, mission, joueur, Map.of("ordre", "RESTER_AU_PALAIS", "vague", 2));
        var suite = (List<Map<String, Object>>) second.getBody().get("dialogues");
        assertThat(suite).extracting(ligne -> ligne.get("id")).doesNotContain("palais_nayla", "palais_touche", "bilan_1");
    }

    @Test
    @DisplayName("Reprendre les dix bilans par HTTP, y compris le prisonnier et la victoire finale")
    @SuppressWarnings("unchecked")
    void parcoursSolkar() {
        Account joueur = register();
        var etat = call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "Solkar", "mode", "HISTOIRE", "heros", "idriss")).getBody();
        String id = (String) etat.get("gameId");
        String partie = "/games/" + id;
        jdbc.update("UPDATE games SET seed = 6 WHERE id = ?::uuid", id);
        for (int numero = 1; numero <= 10; numero++) {
            renforcerSolkar(joueur, partie, etat);
            var recrue = (Map<String, Object>) etat.get("recrue");
            String ordre = recrue.get("indisponibilite").equals(0) ? "DEPLOYER" : "RESTER_AU_PALAIS";
            var reponse = call(HttpMethod.POST, partie + "/campagne/mission", joueur,
                    Map.of("ordre", ordre, "vague", numero));
            assertThat(reponse.getStatusCode()).isEqualTo(HttpStatus.OK);
            var resultat = reponse.getBody();
            etat = call(HttpMethod.GET, "/games/solkar", joueur, null).getBody();
            assertThat(etat).isEqualTo(resultat.get("partie"));
            assertThat(etat).containsEntry("waveNumber", numero);
            System.out.printf("Parcours %d %s PV=%s %s%n", numero, ordre, etat.get("castleHp"), resultat.get("dialogues"));
            if (numero == 5) {
                assertThat(etat).containsEntry("dernierBilan", List.of("chute_idriss", "bilan_5"));
            }
        }
        assertThat(etat).containsEntry("status", "MISSION_ACCOMPLIE").containsEntry("dernierBilan", List.of("bilan_10"));
        assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).isEqualTo(etat);
        assertThat(call(HttpMethod.GET, "/games/solkar", register(), null).getStatusCode()).isEqualTo(HttpStatus.NO_CONTENT);
    }

    private void renforcerSolkar(Account joueur, String partie, Map<String, Object> etat) {
        int or = (int) etat.get("gold");
        var tours = towersOf(etat);
        for (int y : List.of(5, 6, 10, 11)) {
            for (int x = 5; x <= 14; x++) {
                int colonne = x;
                if (tours.stream().anyMatch(t -> t.get("x").equals(colonne) && t.get("y").equals(y))) {
                    continue;
                }
                var type = x % 3 == 0 ? TowerType.MAGE : TowerType.ARCHER;
                if (or < type.baseCost) return;
                var pose = call(HttpMethod.POST, partie + "/towers", joueur,
                        Map.of("towerType", type.name(), "x", x, "y", y));
                assertThat(pose.getStatusCode()).isEqualTo(HttpStatus.CREATED);
                or -= type.baseCost;
            }
        }
    }

    @Test
    @DisplayName("Les trois héros partent ensemble dès la première vague puis reçoivent des ordres distincts")
    @SuppressWarnings("unchecked")
    void ordresEscouade() {
        Account joueur = register();
        var creation = call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "Solkar", "mode", "HISTOIRE")).getBody();
        String mission = "/games/" + creation.get("gameId") + "/campagne/mission";
        var tous = Map.of("zahir", "DEPLOYER", "nayla", "DEPLOYER", "idriss", "DEPLOYER");
        var depart = Map.of("ordres", tous, "vague", 1);
        assertThat(call(HttpMethod.POST, mission, register(), depart).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.POST, mission, joueur, Map.of("ordres", Map.of("zahir", "DEPLOYER"), "vague", 1))
                .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        var reponse = call(HttpMethod.POST, mission, joueur, depart);
        assertThat(reponse.getStatusCode()).isEqualTo(HttpStatus.OK);
        var journal = (List<Map<String, Object>>) reponse.getBody().get("heros");
        assertThat(journal).extracting(t -> t.get("heros")).contains("zahir", "nayla", "idriss");
        var bilan = call(HttpMethod.GET, "/games/solkar", joueur, null).getBody();
        assertThat(bilan).containsEntry("castleHp", 100).isEqualTo(reponse.getBody().get("partie"));
        int prime = (int) ((Map<?, ?>) reponse.getBody().get("vague")).get("goldEarned");
        assertThat(prime).isPositive();
        assertThat(bilan).containsEntry("gold", 250 + prime);
        var equipe = (List<Map<String, Object>>) bilan.get("escouade");
        assertThat(equipe).hasSize(3).allSatisfy(h -> {
            assertThat(h).containsEntry("xp", 1).containsEntry("indisponibilite", 0)
                    .containsEntry("grade", "RECRUE").containsEntry("xpProchainGrade", 3);
            assertThat(h.get("position")).isNotNull();
        });
        assertThat(call(HttpMethod.POST, mission, joueur, depart).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        var ordres = Map.of("zahir", "TENIR", "nayla", "RESTER_AU_PALAIS", "idriss", "DEPLOYER");
        var suite = call(HttpMethod.POST, mission, joueur, Map.of("ordres", ordres, "vague", 2));
        assertThat(suite.getStatusCode()).isEqualTo(HttpStatus.OK);
        var reprise = call(HttpMethod.GET, "/games/solkar", joueur, null).getBody();
        assertThat(reprise).isEqualTo(suite.getBody().get("partie"));
        var suivants = (List<Map<String, Object>>) reprise.get("escouade");
        assertThat(suivants.get(0)).containsEntry("xp", 2).containsEntry("progression", equipe.get(0).get("progression"));
        assertThat(suivants.get(1)).containsEntry("xp", 1).containsEntry("pv", equipe.get(1).get("pv"));
        assertThat(suivants.get(1).get("position")).isNull();
        assertThat(suivants.get(2)).containsEntry("xp", 2);
    }

    @Test
    @DisplayName("Le conseil conserve Facile à la reprise et réserve ce choix à l’Histoire")
    void difficulteSolkar() {
        var joueur = register();
        var facile = Map.of("castleName", "Solkar", "mode", "HISTOIRE", "difficulte", "FACILE");
        var creation = call(HttpMethod.POST, "/games", joueur, facile);
        assertThat(creation.getBody()).containsEntry("difficulte", "FACILE");
        assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).containsEntry("difficulte", "FACILE");
        var mission = "/games/" + creation.getBody().get("gameId") + "/campagne/mission";
        var ordre = Map.of("ordre", "DEPLOYER", "heros", "zahir", "vague", 1);
        assertThat(call(HttpMethod.POST, mission, joueur, ordre).getStatusCode()).isEqualTo(HttpStatus.OK);
        assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).containsEntry("difficulte", "FACILE");
        for (var invalide : List.of(Map.of("castleName", "Solkar", "mode", "SURVIE", "difficulte", "FACILE"),
                Map.of("castleName", "Solkar", "mode", "HISTOIRE", "difficulte", "INFERNAL"))) {
            assertThat(call(HttpMethod.POST, "/games", joueur, invalide).getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        }
    }

    @ParameterizedTest
    @ValueSource(booleans = {false, true})
    @DisplayName("Le seuil résiste entre deux vagues et la dernière borne clôt une seule fois la mission")
    @SuppressWarnings("unchecked")
    void fermerSolkar(boolean avecBriseur) {
        var joueur = register();
        var creation = call(HttpMethod.POST, "/games", joueur,
                Map.of("castleName", "Solkar", "mode", "HISTOIRE", "difficulte", "FACILE")).getBody();
        String id = creation.get("gameId").toString();
        String mission = "/games/" + id + "/campagne/mission";
        var ordres = Map.of("zahir", "DEPLOYER", "nayla", "DEPLOYER", "idriss", "DEPLOYER");
        jdbc.update("UPDATE games SET seed = 6 WHERE id = ?::uuid", id);
        for (int numero = 1; numero <= 6; numero++) {
            renforcerSolkar(joueur, "/games/" + id, call(HttpMethod.GET, "/games/solkar", joueur, null).getBody());
            var retour = call(HttpMethod.POST, mission, joueur, Map.of("ordres", ordres, "vague", numero));
            assertThat(retour.getStatusCode()).isEqualTo(HttpStatus.OK);
        }
        var reprise = call(HttpMethod.GET, "/games/solkar", joueur, null).getBody();
        assertThat(reprise).containsKey("seuil");
        if (((Map<String, Object>) reprise.get("seuil")).get("premiere").equals(2)) {
            var suite = call(HttpMethod.POST, mission, joueur, Map.of("ordres", ordres, "vague", 7));
            assertThat(suite.getStatusCode()).isEqualTo(HttpStatus.OK);
            reprise = call(HttpMethod.GET, "/games/solkar", joueur, null).getBody();
        }
        int numeroRepris = (int) reprise.get("waveNumber");
        assertThat((Map<String, Object>) reprise.get("seuil")).containsEntry("premiere", 1);
        assertThat(call(HttpMethod.POST, mission, joueur, Map.of("ordres", ordres, "vague", 6))
                .getStatusCode()).isEqualTo(HttpStatus.BAD_REQUEST);
        assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).isEqualTo(reprise);
        if (avecBriseur) numeroRepris = 9;
        jdbc.update("UPDATE games SET frappes_seuil = 3, wave_number = ? WHERE id = ?::uuid", numeroRepris, id);
        var fin = call(HttpMethod.POST, mission, joueur, Map.of("ordres", ordres, "vague", numeroRepris + 1)).getBody();
        var bilan = call(HttpMethod.GET, "/games/solkar", joueur, null).getBody();
        assertThat(bilan).isEqualTo(fin.get("partie")).containsEntry("status", "MISSION_ACCOMPLIE");
        var scenes = (List<String>) bilan.get("dernierBilan");
        if (avecBriseur) {
            assertThat(fin.toString()).contains("BRISEUR");
            assertThat(scenes).containsSubsequence("sommation", "rappel_briseur", "fermeture_briseur")
                    .doesNotContain("fermeture");
        } else {
            assertThat(scenes).containsOnlyOnce("fermeture").doesNotContain("sommation");
        }
        assertThat(call(HttpMethod.POST, mission, joueur, Map.of("ordres", ordres, "vague", numeroRepris + 2))
                .getStatusCode()).isEqualTo(HttpStatus.CONFLICT);
        assertThat(call(HttpMethod.GET, "/games/solkar", joueur, null).getBody()).isEqualTo(bilan);
        var phases = (List<Map<String, Object>>) fin.get("dragon");
        assertThat(phases).extracting(e -> e.get("phase"))
                .containsExactly("ALERTE", "SOUFFLE", "VISEE", "TRAIT", "FERMETURE");
        assertThat(phases.get(2)).containsEntry("heros", "idriss");
        assertThat(phases.get(3)).containsEntry("heros", "idriss");
    }
}
