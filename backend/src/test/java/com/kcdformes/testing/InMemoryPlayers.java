package com.kcdformes.testing;

import com.kcdformes.domain.port.out.AccountRepository;
import com.kcdformes.domain.port.out.AccountRepository.Account;
import com.kcdformes.domain.port.out.GuestRepository;
import com.kcdformes.domain.port.out.MapScoreRepository;
import com.kcdformes.domain.port.out.PlayerRepository;

import java.time.Instant;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;

/** Joueurs et scores par carte en mémoire : doublure des ports servis par la table players. */
public class InMemoryPlayers implements PlayerRepository {

    private record ScoreKey(UUID playerId, String mapId) {}

    private final Map<UUID, PlayerData> players = new HashMap<>();
    private final Map<ScoreKey, Integer> scores = new HashMap<>();
    private final Map<UUID, Instant> guestCreations = new HashMap<>();
    private final Map<String, Account> accounts = new HashMap<>();

    public UUID add(String username, int bestWave) {
        UUID id = UUID.randomUUID();
        players.put(id, new PlayerData(id, username, 1000, bestWave, false));
        return id;
    }

    public UUID addGuest(String username, int bestWave) {
        UUID id = UUID.randomUUID();
        players.put(id, new PlayerData(id, username, 1000, bestWave, true));
        guestCreations.put(id, Instant.now());
        return id;
    }

    @Override
    public Optional<PlayerData> findById(UUID id) {
        return Optional.ofNullable(players.get(id));
    }

    @Override
    public void updateBestWave(UUID playerId, int bestWave) {
        players.computeIfPresent(playerId,
                (id, player) -> new PlayerData(id, player.username(), player.elo(), bestWave, player.guest()));
    }

    @Override
    public List<PlayerData> findTopByBestWave(int limit) {
        return players.values().stream()
                .filter(player -> !player.guest())
                .sorted(Comparator.comparingInt(PlayerData::bestWave).reversed().thenComparing(PlayerData::username))
                .limit(limit)
                .toList();
    }

    @Override
    public long countWithBestWaveAbove(int bestWave) {
        return players.values().stream().filter(player -> !player.guest() && player.bestWave() > bestWave).count();
    }

    /** Vue « scores par carte » des mêmes joueurs. */
    public MapScoreRepository mapScores() {
        return new MapScores();
    }

    /** Vue « invités » des mêmes joueurs. */
    public GuestRepository guests() {
        return new Guests();
    }

    /** Vue « comptes » des mêmes joueurs. */
    public AccountRepository accounts() {
        return new Accounts();
    }

    private class Guests implements GuestRepository {

        @Override
        public UUID create(String username) {
            return addGuest(username, 0);
        }

        @Override
        public long count() {
            return guestCreations.size();
        }

        @Override
        public boolean promote(UUID guestId, String username, String email, String passwordHash) {
            if (guestCreations.remove(guestId) == null) return false;
            PlayerData guest = players.get(guestId);
            players.put(guestId, new PlayerData(guestId, username, guest.elo(), guest.bestWave(), false));
            accounts.put(email, new Account(guestId, username, passwordHash));
            return true;
        }

        @Override
        public int deleteCreatedBefore(Instant limit) {
            List<UUID> expired = guestCreations.keySet().stream()
                    .filter(id -> guestCreations.get(id).isBefore(limit))
                    .toList();
            expired.forEach(guestCreations::remove);
            expired.forEach(players::remove);
            return expired.size();
        }
    }

    private class Accounts implements AccountRepository {

        @Override
        public boolean existsByUsername(String username) {
            return players.values().stream().anyMatch(player -> player.username().equals(username));
        }

        @Override
        public boolean existsByEmail(String email) {
            return accounts.containsKey(email);
        }

        @Override
        public Optional<Account> findByUsername(String username) {
            return accounts.values().stream().filter(account -> account.username().equals(username)).findFirst();
        }

        @Override
        public Account create(String username, String email, String passwordHash) {
            Account account = new Account(add(username, 0), username, passwordHash);
            accounts.put(email, account);
            return account;
        }
    }

    private class MapScores implements MapScoreRepository {

        @Override
        public Optional<MapScore> find(UUID playerId, String mapId) {
            return Optional.ofNullable(scores.get(new ScoreKey(playerId, mapId)))
                    .map(bestWave -> new MapScore(playerId, players.get(playerId).username(), bestWave));
        }

        @Override
        public void save(UUID playerId, String mapId, int bestWave) {
            scores.put(new ScoreKey(playerId, mapId), bestWave);
        }

        @Override
        public List<MapScore> findTop(String mapId, int limit) {
            return scores.keySet().stream()
                    .filter(key -> key.mapId().equals(mapId) && !players.get(key.playerId()).guest())
                    .flatMap(key -> find(key.playerId(), mapId).stream())
                    .sorted(Comparator.comparingInt(MapScore::bestWave).reversed().thenComparing(MapScore::username))
                    .limit(limit)
                    .toList();
        }

        @Override
        public long countWithBestWaveAbove(String mapId, int bestWave) {
            return findTop(mapId, Integer.MAX_VALUE).stream().filter(score -> score.bestWave() > bestWave).count();
        }
    }
}
