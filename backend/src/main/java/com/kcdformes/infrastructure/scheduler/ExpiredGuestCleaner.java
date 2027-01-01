package com.kcdformes.infrastructure.scheduler;

import com.kcdformes.application.usecase.GuestService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.Instant;
import java.util.concurrent.TimeUnit;

/**
 * Efface régulièrement les invités dont le jeton a expiré. Passages rapprochés pour que chacun
 * reste court : cette tâche partage son thread avec la boucle de jeu (MatchTicker).
 */
@Component
public class ExpiredGuestCleaner {

    private static final Logger log = LoggerFactory.getLogger(ExpiredGuestCleaner.class);

    private final GuestService guestService;

    public ExpiredGuestCleaner(GuestService guestService) {
        this.guestService = guestService;
    }

    @Scheduled(fixedDelay = 10, initialDelay = 1, timeUnit = TimeUnit.MINUTES)
    public void clean() {
        int deleted = guestService.deleteExpired(Instant.now());
        if (deleted > 0) log.info("{} invité(s) périmé(s) effacé(s)", deleted);
    }
}
