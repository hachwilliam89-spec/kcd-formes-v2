package com.kcdformes.infrastructure.scheduler;

import com.kcdformes.application.usecase.AbandonedMatchService;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

import java.time.Instant;

/** Passe régulièrement effacer les matchs abandonnés. */
@Component
public class AbandonedMatchCleaner {

    private static final long INTERVAL_MS = 30_000;

    private final AbandonedMatchService abandonedMatchService;

    public AbandonedMatchCleaner(AbandonedMatchService abandonedMatchService) {
        this.abandonedMatchService = abandonedMatchService;
    }

    @Scheduled(fixedRate = INTERVAL_MS)
    public void clean() {
        abandonedMatchService.deleteAbandoned(Instant.now());
    }
}
