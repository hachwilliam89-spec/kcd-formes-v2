package com.kcdformes.application.usecase;

import com.kcdformes.application.usecase.AuthService.Session;
import com.kcdformes.domain.exception.GuestLimitReachedException;
import com.kcdformes.domain.port.out.AccessTokenIssuer;
import com.kcdformes.domain.port.out.AccountRepository;
import com.kcdformes.domain.port.out.GuestRepository;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.Instant;
import java.util.UUID;
import java.util.concurrent.ThreadLocalRandom;

/**
 * « Essayer sans compte » : un invité joue en solo sans email ni mot de passe. Il n'est pas
 * classé, et disparaît avec ses parties une fois son jeton expiré, sauf s'il crée un compte.
 */
@Service
public class GuestService {

    // La création est ouverte à tous : ce plafond borne la place qu'un abus peut prendre en
    // base. La limite par adresse IP est posée par le proxy (docker-compose.prod.yml).
    static final int MAX_GUESTS = 5_000;

    // Une requête envoyée juste avant l'expiration du jeton doit encore trouver son joueur.
    private static final Duration DELETION_MARGIN = Duration.ofHours(1);

    private final GuestRepository guestRepository;
    private final AccountRepository accountRepository;
    private final PasswordEncoder passwordEncoder;
    private final AccessTokenIssuer tokenIssuer;

    public GuestService(GuestRepository guestRepository,
                        AccountRepository accountRepository,
                        PasswordEncoder passwordEncoder,
                        AccessTokenIssuer tokenIssuer) {
        this.guestRepository = guestRepository;
        this.accountRepository = accountRepository;
        this.passwordEncoder = passwordEncoder;
        this.tokenIssuer = tokenIssuer;
    }

    @Transactional
    public Session openSession() {
        if (guestRepository.count() >= MAX_GUESTS) {
            throw new GuestLimitReachedException();
        }
        String username = availableUsername();
        UUID guestId = guestRepository.create(username);
        return new Session(tokenIssuer.generateGuestToken(guestId, username), guestId, username, true);
    }

    /** L'invité devient un compte : sa partie, ses déblocages et ses scores le suivent, et il entre au classement. */
    @Transactional
    public Session createAccount(UUID guestId, String username, String email, String password) {
        AuthService.requireAvailable(accountRepository, username, email);
        if (!guestRepository.promote(guestId, username, email, passwordEncoder.encode(password))) {
            throw new IllegalArgumentException("Tu as déjà un compte.");
        }
        return new Session(tokenIssuer.generateToken(guestId, username), guestId, username, false);
    }

    @Transactional
    public int deleteExpired(Instant now) {
        return guestRepository.deleteCreatedBefore(now.minus(tokenIssuer.tokenLifetime()).minus(DELETION_MARGIN));
    }

    private String availableUsername() {
        String username;
        do {
            username = "Invité-" + ThreadLocalRandom.current().nextInt(100_000, 1_000_000);
        } while (accountRepository.existsByUsername(username));
        return username;
    }
}
