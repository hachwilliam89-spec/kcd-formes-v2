package com.kcdformes.integration;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.http.HttpMethod;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.web.client.RestClient;

import java.util.Map;
import java.util.UUID;

/**
 * Socle des tests d'intégration : application complète sur un port aléatoire et
 * vrai PostgreSQL migré par Flyway. Lancés par ./mvnw verify -Pintegration.
 *
 * Chaque test crée ses propres comptes : aucun nettoyage de base nécessaire.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("integration")
abstract class IntegrationTest {

    protected record Account(String token, String playerId, String username) {}

    @LocalServerPort
    protected int port;

    @Autowired
    protected JdbcTemplate jdbc;

    /** Appelle l'API en HTTP ; les statuts d'erreur sont renvoyés au test au lieu de lever une exception. */
    protected ResponseEntity<Map<String, Object>> call(HttpMethod method, String path, Account account, Object body) {
        RestClient.RequestBodySpec request = RestClient.create("http://localhost:" + port)
                .method(method)
                .uri("/api/v1" + path);
        if (account != null) request.header("Authorization", "Bearer " + account.token());
        if (body != null) request.body(body);
        return request.retrieve()
                .onStatus(status -> status.isError(), (req, res) -> { })
                .toEntity(new ParameterizedTypeReference<>() { });
    }

    protected Account register() {
        String username = "it-" + UUID.randomUUID();
        Map<String, Object> created = call(HttpMethod.POST, "/auth/register", null, Map.of(
                "username", username,
                "email", username + "@example.com",
                "password", "motdepasse-de-test")).getBody();
        return new Account((String) created.get("token"), (String) created.get("playerId"), username);
    }
}
