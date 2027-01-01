package com.kcdformes.application.usecase;

import com.kcdformes.domain.exception.GuestLimitReachedException;
import com.kcdformes.domain.port.out.AccessTokenIssuer;
import com.kcdformes.testing.InMemoryPlayers;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.security.crypto.password.NoOpPasswordEncoder;

import java.time.Duration;
import java.time.Instant;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

@SuppressWarnings("deprecation") // NoOpPasswordEncoder : doublure sans hachage, réservée aux tests
class GuestServiceTest {

    private static final Duration TOKEN_LIFETIME = Duration.ofHours(24);

    private final InMemoryPlayers players = new InMemoryPlayers();
    private final GuestService guestService = new GuestService(
            players.guests(), players.accounts(), NoOpPasswordEncoder.getInstance(), new FakeTokenIssuer());

    private static class FakeTokenIssuer implements AccessTokenIssuer {
        @Override
        public String generateToken(UUID playerId, String username) {
            return "compte:" + playerId;
        }

        @Override
        public String generateGuestToken(UUID playerId, String username) {
            return "invité:" + playerId;
        }

        @Override
        public Duration tokenLifetime() {
            return TOKEN_LIFETIME;
        }
    }

    @Test
    @DisplayName("Essayer sans compte : un joueur invité est créé, avec un jeton d'invité")
    void openSession_createsGuest() {
        var session = guestService.openSession();

        assertThat(session.guest()).isTrue();
        assertThat(session.token()).isEqualTo("invité:" + session.playerId());
        assertThat(session.username()).startsWith("Invité-");
        assertThat(players.findById(session.playerId()).orElseThrow().guest()).isTrue();
    }

    @Test
    @DisplayName("Au-delà du nombre maximal d'invités, l'essai est refusé sans rien créer")
    void openSession_isCapped() {
        for (int i = 0; i < GuestService.MAX_GUESTS; i++) players.addGuest("Invité-" + i, 0);

        assertThatThrownBy(guestService::openSession).isInstanceOf(GuestLimitReachedException.class);
        assertThat(players.guests().count()).isEqualTo(GuestService.MAX_GUESTS);
    }

    @Test
    @DisplayName("Créer un compte garde la progression de l'invité et le fait entrer au classement")
    void createAccount_keepsProgress() {
        UUID guest = players.addGuest("Invité-1", 7);

        var session = guestService.createAccount(guest, "kim", "kim@test.com", "motdepasse");

        assertThat(session.guest()).isFalse();
        assertThat(session.token()).isEqualTo("compte:" + guest);
        assertThat(players.findTopByBestWave(10)).singleElement().satisfies(player -> {
            assertThat(player.id()).isEqualTo(guest);
            assertThat(player.username()).isEqualTo("kim");
            assertThat(player.bestWave()).isEqualTo(7);
        });
        assertThat(players.accounts().findByUsername("kim")).isPresent();
    }

    @Test
    @DisplayName("Créer un compte avec un nom déjà pris : refusé, l'invité garde sa session")
    void createAccount_duplicateUsername_isRefused() {
        players.add("kim", 3);
        UUID guest = players.addGuest("Invité-1", 7);

        assertThatThrownBy(() -> guestService.createAccount(guest, "kim", "autre@test.com", "motdepasse"))
                .hasMessage("Ce nom d'utilisateur est déjà pris.");
        assertThat(players.findById(guest).orElseThrow().guest()).isTrue();
    }

    @Test
    @DisplayName("Un compte existant ne peut pas être réécrit par la création de compte d'un invité")
    void createAccount_onRegisteredPlayer_isRefused() {
        UUID registered = players.add("alice", 12);

        assertThatThrownBy(() -> guestService.createAccount(registered, "voleur", "v@test.com", "motdepasse"))
                .isInstanceOf(IllegalArgumentException.class);
        assertThat(players.findById(registered).orElseThrow().username()).isEqualTo("alice");
    }

    @Test
    @DisplayName("Un invité est effacé une fois son jeton expiré, jamais avant")
    void deleteExpired_waitsForTheTokenToExpire() {
        UUID guest = guestService.openSession().playerId();
        UUID registered = players.add("alice", 12);

        guestService.deleteExpired(Instant.now().plus(TOKEN_LIFETIME));
        assertThat(players.findById(guest)).isPresent();

        guestService.deleteExpired(Instant.now().plus(TOKEN_LIFETIME).plus(Duration.ofHours(2)));
        assertThat(players.findById(guest)).isEmpty();
        assertThat(players.findById(registered)).isPresent();
    }
}
