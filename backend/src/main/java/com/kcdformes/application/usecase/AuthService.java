package com.kcdformes.application.usecase;

import com.kcdformes.domain.port.out.AccessTokenIssuer;
import com.kcdformes.domain.port.out.AccountRepository;
import com.kcdformes.domain.port.out.AccountRepository.Account;
import com.kcdformes.domain.port.out.PlayerRepository;
import com.kcdformes.domain.port.out.PlayerRepository.PlayerData;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.UUID;

@Service
public class AuthService {

    /** Joueur authentifié et son jeton d'accès ; guest : il joue sans compte (voir GuestService). */
    public record Session(String token, UUID playerId, String username, boolean guest) {}

    private final AccountRepository accountRepository;
    private final PlayerRepository playerRepository;
    private final PasswordEncoder passwordEncoder;
    private final AccessTokenIssuer tokenIssuer;

    public AuthService(AccountRepository accountRepository,
                       PlayerRepository playerRepository,
                       PasswordEncoder passwordEncoder,
                       AccessTokenIssuer tokenIssuer) {
        this.accountRepository = accountRepository;
        this.playerRepository = playerRepository;
        this.passwordEncoder = passwordEncoder;
        this.tokenIssuer = tokenIssuer;
    }

    @Transactional
    public Session register(String username, String email, String password) {
        requireAvailable(accountRepository, username, email);
        return openSession(accountRepository.create(username, email, passwordEncoder.encode(password)));
    }

    // Même message que l'utilisateur soit inconnu ou le mot de passe faux : la
    // réponse ne révèle pas quels comptes existent. Pas de transaction : le hachage est lent, il ne
    // doit pas retenir une connexion à la base.
    public Session login(String username, String password) {
        Account account = accountRepository.findByUsername(username)
                .orElseThrow(AuthService::invalidCredentials);
        if (!passwordEncoder.matches(password, account.passwordHash())) {
            throw invalidCredentials();
        }
        return openSession(account);
    }

    @Transactional(readOnly = true)
    public PlayerData getProfile(UUID playerId) {
        return playerRepository.findById(playerId)
                .orElseThrow(() -> new IllegalArgumentException("Player not found: " + playerId));
    }

    static void requireAvailable(AccountRepository accountRepository, String username, String email) {
        if (accountRepository.existsByUsername(username)) {
            throw new IllegalArgumentException("Ce nom d'utilisateur est déjà pris.");
        }
        if (accountRepository.existsByEmail(email)) {
            throw new IllegalArgumentException("Cette adresse email est déjà utilisée.");
        }
    }

    private static IllegalArgumentException invalidCredentials() {
        return new IllegalArgumentException("Identifiants incorrects.");
    }

    private Session openSession(Account account) {
        String token = tokenIssuer.generateToken(account.id(), account.username());
        return new Session(token, account.id(), account.username(), false);
    }
}
