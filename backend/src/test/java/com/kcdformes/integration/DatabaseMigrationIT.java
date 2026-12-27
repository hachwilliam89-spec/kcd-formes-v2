package com.kcdformes.integration;

import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;

import static org.assertj.core.api.Assertions.assertThat;

class DatabaseMigrationIT extends IntegrationTest {

    @Autowired
    private Flyway flyway;

    // Le démarrage du contexte vérifie déjà que le schéma migré correspond aux
    // entités JPA (ddl-auto: validate).
    @Test
    @DisplayName("L'application démarre sur un schéma PostgreSQL entièrement migré")
    void contextStartsOnFullyMigratedSchema() {
        assertThat(flyway.info().applied()).isNotEmpty();
        assertThat(flyway.info().pending()).isEmpty();
    }
}
