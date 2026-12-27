package com.kcdformes.application.usecase;

import com.kcdformes.domain.model.match.Match;
import com.kcdformes.domain.model.match.MatchMode;
import com.kcdformes.domain.model.match.MatchPlayer;
import com.kcdformes.infrastructure.persistence.repository.InMemoryMatchRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.time.Instant;
import java.util.HashSet;
import java.util.Set;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/** Parties abandonnées sans « quitter » : effacées, mais seulement après un délai de retour. */
class AbandonedMatchServiceTest {

    private static final Instant START = Instant.parse("2026-01-01T12:00:00Z");

    private final UUID host = UUID.randomUUID();
    private final UUID guest = UUID.randomUUID();
    private final Set<UUID> connected = new HashSet<>(Set.of(host, guest));
    private final InMemoryMatchRepository matches = new InMemoryMatchRepository();
    private final AbandonedMatchService service = new AbandonedMatchService(matches, connected::contains);

    private Match match() {
        Match match = new Match(UUID.randomUUID(), "ABCD", MatchMode.COOP);
        match.addPlayer(new MatchPlayer(host, "hôte"));
        match.addPlayer(new MatchPlayer(guest, "invité"));
        return matches.save(match);
    }

    private boolean existsAfterCheckAt(Match match, Instant now) {
        service.deleteAbandoned(now);
        return matches.findById(match.getId()).isPresent();
    }

    @Test
    @DisplayName("Plus personne depuis 5 minutes : la partie et son code sont effacés")
    void deserted_isDeletedAfterGracePeriod() {
        Match match = match();
        connected.clear();

        assertThat(existsAfterCheckAt(match, START)).isTrue();
        assertThat(existsAfterCheckAt(match, START.plusSeconds(299))).isTrue();
        assertThat(existsAfterCheckAt(match, START.plusSeconds(300))).isFalse();
        assertThat(matches.findByCode("ABCD")).isEmpty();
    }

    @Test
    @DisplayName("Un seul joueur encore là suffit à garder la partie")
    void onePlayerLeft_keepsMatch() {
        Match match = match();
        connected.remove(guest);

        assertThat(existsAfterCheckAt(match, START)).isTrue();
        assertThat(existsAfterCheckAt(match, START.plusSeconds(3600))).isTrue();
    }

    @Test
    @DisplayName("Un joueur qui revient remet le délai à zéro")
    void reconnection_resetsGracePeriod() {
        Match match = match();
        connected.clear();
        service.deleteAbandoned(START);
        connected.add(host);
        service.deleteAbandoned(START.plusSeconds(200));
        connected.clear();

        assertThat(existsAfterCheckAt(match, START.plusSeconds(301))).isTrue();
        assertThat(existsAfterCheckAt(match, START.plusSeconds(601))).isFalse();
    }
}
