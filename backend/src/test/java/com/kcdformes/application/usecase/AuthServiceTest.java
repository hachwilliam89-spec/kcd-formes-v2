package com.kcdformes.application.usecase;

import com.kcdformes.domain.port.out.AccessTokenIssuer;
import com.kcdformes.domain.port.out.AccountRepository;
import com.kcdformes.domain.port.out.AccountRepository.Account;
import com.kcdformes.domain.port.out.PlayerRepository;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.crypto.password.PasswordEncoder;

import java.util.Optional;
import java.util.UUID;

import static org.assertj.core.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {

    @Mock AccountRepository accountRepository;
    @Mock PlayerRepository playerRepository;
    @Mock PasswordEncoder passwordEncoder;
    @Mock AccessTokenIssuer tokenIssuer;

    @InjectMocks AuthService authService;

    private final Account account = new Account(UUID.randomUUID(), "kimtest", "hashed");

    @Test
    @DisplayName("Register — new user — returns token")
    void register_newUser_returnsToken() {
        when(accountRepository.existsByUsername("kimtest")).thenReturn(false);
        when(accountRepository.existsByEmail("kim@test.com")).thenReturn(false);
        when(passwordEncoder.encode("password123")).thenReturn("hashed");
        when(accountRepository.create("kimtest", "kim@test.com", "hashed")).thenReturn(account);
        when(tokenIssuer.generateToken(any(), any())).thenReturn("jwt-token");

        var response = authService.register("kimtest", "kim@test.com", "password123");

        assertThat(response.token()).isEqualTo("jwt-token");
        assertThat(response.username()).isEqualTo("kimtest");
    }

    @Test
    @DisplayName("Register — duplicate username — throws")
    void register_duplicateUsername_throws() {
        when(accountRepository.existsByUsername("kimtest")).thenReturn(true);

        assertThatThrownBy(() -> authService.register("kimtest", "kim@test.com", "password123"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("Ce nom d'utilisateur est déjà pris.");
    }

    @Test
    @DisplayName("Inscription avec un email déjà utilisé : refusée, sans parler d'email invalide")
    void register_duplicateEmail_throws() {
        when(accountRepository.existsByEmail("kim@test.com")).thenReturn(true);

        assertThatThrownBy(() -> authService.register("kimtest", "kim@test.com", "password123"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("Cette adresse email est déjà utilisée.");
        verify(accountRepository, never()).create(any(), any(), any());
    }

    @Test
    @DisplayName("Login — valid credentials — returns token")
    void login_validCredentials_returnsToken() {
        when(accountRepository.findByUsername("kimtest")).thenReturn(Optional.of(account));
        when(passwordEncoder.matches("password123", "hashed")).thenReturn(true);
        when(tokenIssuer.generateToken(any(), any())).thenReturn("jwt-token");

        var response = authService.login("kimtest", "password123");

        assertThat(response.token()).isEqualTo("jwt-token");
    }

    @Test
    @DisplayName("Login — wrong password — throws")
    void login_wrongPassword_throws() {
        when(accountRepository.findByUsername("kimtest")).thenReturn(Optional.of(account));
        when(passwordEncoder.matches("wrongpass", "hashed")).thenReturn(false);

        assertThatThrownBy(() -> authService.login("kimtest", "wrongpass"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessage("Identifiants incorrects.");
    }

    @Test
    @DisplayName("Connexion à un compte inconnu : même message que pour un mauvais mot de passe")
    void login_unknownUser_doesNotRevealIt() {
        when(accountRepository.findByUsername("inconnu")).thenReturn(Optional.empty());

        assertThatThrownBy(() -> authService.login("inconnu", "password123"))
                .hasMessage("Identifiants incorrects.");
    }
}
