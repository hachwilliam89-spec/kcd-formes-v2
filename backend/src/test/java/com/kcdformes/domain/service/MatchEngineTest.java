package com.kcdformes.domain.service;

import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.model.TargetingMode;
import com.kcdformes.domain.model.Tower;
import com.kcdformes.domain.model.TowerType;
import com.kcdformes.domain.model.match.LiveEnemy;
import com.kcdformes.domain.model.match.MatchGameState;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.within;

/**
 * Boucle live du multijoueur, un tick à la fois. Sauf mention contraire : carte
 * désert, dont la première voie longe y = 3 de x = 0 à x = 17 (l'index de chemin
 * vaut donc x), sans apparition d'ennemis pour isoler le comportement testé.
 */
class MatchEngineTest {

    private static final double TICK_MS = 120;
    private static final int HUGE_HP = 1_000_000;
    private static final int LANE_Y = 3;

    private final MatchEngine engine = new MatchEngine(new PathfindingService());
    private MatchGameState state;

    @BeforeEach
    void setUp() {
        state = engine.start(MapCatalog.buildMap("desert"));
    }

    private void suspendSpawns() {
        state.spawnQueue.clear();
        state.ticksToNextSpawn = Integer.MAX_VALUE;
    }

    private void step(int ticks) {
        for (int i = 0; i < ticks; i++) engine.step(state, TICK_MS);
    }

    private LiveEnemy enemyAt(EnemyType type, int x, int hp) {
        LiveEnemy enemy = new LiveEnemy(type, x, LANE_Y, hp);
        enemy.pathIndex = x;
        state.enemies.add(enemy);
        return enemy;
    }

    private Tower towerAt(TowerType type, int x, int y) {
        Tower tower = new Tower(type, x, y);
        state.map.placeTower(tower);
        return tower;
    }

    private static int damageTaken(LiveEnemy enemy) {
        return enemy.maxHp - enemy.hp;
    }

    @Nested
    @DisplayName("Vagues et apparitions")
    class Waves {

        @Test
        @DisplayName("Départ : 250 or, château intact, vague 1 en file et aucun ennemi sur la carte")
        void start_preparesFirstWave() {
            assertThat(state.gold).isEqualTo(250);
            assertThat(state.castleHp).isEqualTo(state.castleMaxHp).isEqualTo(100);
            assertThat(state.wave).isEqualTo(1);
            assertThat(state.enemies).isEmpty();
            assertThat(state.spawnQueue).isNotEmpty().containsOnly(EnemyType.GOBLIN);
        }

        @Test
        @DisplayName("Les ennemis apparaissent un par un, espacés dans le temps")
        void enemiesSpawnOneByOne() {
            step(1);
            assertThat(state.enemies).hasSize(1);
            step(4);
            assertThat(state.enemies).hasSize(1);
            step(1);
            assertThat(state.enemies).hasSize(2);
        }

        @Test
        @DisplayName("Plateau saturé (80 ennemis) : la file patiente, puis reprend dès qu'une place se libère")
        void spawnPausesAtEnemyCap() {
            for (int i = 0; i < 80; i++) enemyAt(EnemyType.TROLL, 0, HUGE_HP);
            int queued = state.spawnQueue.size();

            step(10);
            assertThat(state.enemies).hasSize(80);
            assertThat(state.spawnQueue).hasSize(queued);

            state.enemies.removeFirst();
            step(1);
            assertThat(state.spawnQueue).hasSize(queued - 1);
        }

        @Test
        @DisplayName("File vide : la vague suivante part sans attendre que le plateau soit vide, et verse le revenu")
        void nextWaveStartsWithEnemiesStillAlive() {
            enemyAt(EnemyType.TROLL, 0, HUGE_HP);
            state.spawnQueue.clear();
            state.income = 12;

            step(1);

            assertThat(state.wave).isEqualTo(2);
            assertThat(state.gold).isEqualTo(262);
            assertThat(state.spawnQueue).contains(EnemyType.ORC);
            assertThat(state.enemies).hasSize(1);
        }

        @Test
        @DisplayName("Vague 10 : ouverte par le Boss, et identique sur les deux plateaux d'un versus")
        void tenthWave_opensWithBossAndIsTheSameForBothPlayers() {
            MatchGameState other = engine.start(MapCatalog.buildMap("desert"));
            for (MatchGameState board : List.of(state, other)) {
                board.spawnQueue.clear();
                board.wave = 9;
                engine.step(board, TICK_MS);
            }

            assertThat(state.spawnQueue.peek()).isEqualTo(EnemyType.BOSS_WARLORD);
            assertThat(state.spawnQueue).containsOnly(EnemyType.GOBLIN, EnemyType.ORC, EnemyType.TROLL,
                    EnemyType.DARK_KNIGHT, EnemyType.SAPEUR, EnemyType.CHARIOT, EnemyType.BOSS_WARLORD)
                    .doesNotContain(EnemyType.BRISEUR);
            assertThat(state.spawnQueue).containsExactlyElementsOf(other.spawnQueue);
        }

        @ParameterizedTest(name = "vague {0} : {1} PV")
        @CsvSource({"1, 100", "2, 116", "12, 512", "13, 553"})
        @DisplayName("PV des ennemis : +16 % par vague, puis +8 % après la vague 12")
        void enemyHpScalesWithWave(int wave, int expectedHp) {
            suspendSpawns();
            state.wave = wave;
            state.incomingSends.add(EnemyType.ORC);

            step(1);

            assertThat(state.enemies).singleElement().satisfies(orc -> assertThat(orc.maxHp).isEqualTo(expectedHp));
        }

        @Test
        @DisplayName("Envois de l'adversaire : un par tick, dans l'ordre")
        void incomingSendsSpawnOnePerTick() {
            suspendSpawns();
            state.incomingSends.addAll(List.of(EnemyType.TROLL, EnemyType.SAPEUR));

            step(1);
            assertThat(state.enemies).extracting(e -> e.type).containsExactly(EnemyType.TROLL);
            step(1);
            assertThat(state.enemies).extracting(e -> e.type).containsExactly(EnemyType.TROLL, EnemyType.SAPEUR);
        }

        @Test
        @DisplayName("Carte à plusieurs voies : les ennemis sont répartis à tour de rôle")
        void enemiesAreSpreadOverLanes() {
            state = engine.start(MapCatalog.buildMap("spring"));
            suspendSpawns();
            for (int i = 0; i < 5; i++) state.incomingSends.add(EnemyType.TROLL);

            step(5);

            assertThat(state.enemies).extracting(e -> e.laneIndex).containsExactly(0, 1, 2, 3, 0);
        }
    }

    @Nested
    @DisplayName("Déplacement et château")
    class MovementAndCastle {

        @BeforeEach
        void noSpawns() {
            suspendSpawns();
        }

        @Test
        @DisplayName("Un ennemi avance de sa vitesse à chaque tick")
        void enemyAdvancesAtItsSpeed() {
            LiveEnemy orc = enemyAt(EnemyType.ORC, 2, HUGE_HP);

            step(5);

            assertThat(orc.x).isCloseTo(2 + 5 * EnemyType.ORC.speed, within(1e-9));
            assertThat(orc.y).isEqualTo(LANE_Y);
        }

        private LiveEnemy enemyAtCastleGate(EnemyType type) {
            LiveEnemy enemy = new LiveEnemy(type, 18.99, 13, HUGE_HP);
            enemy.pathIndex = state.path.size() - 2;
            state.enemies.add(enemy);
            return enemy;
        }

        @Test
        @DisplayName("Ennemi arrivé au château : il l'endommage et disparaît sans rapporter d'or")
        void enemyReachingCastle_damagesIt() {
            enemyAtCastleGate(EnemyType.TROLL);

            step(1);

            assertThat(state.castleHp).isEqualTo(100 - EnemyType.TROLL.castleDamage);
            assertThat(state.enemies).isEmpty();
            assertThat(state.gold).isEqualTo(250);
            assertThat(state.enemiesKilled).isZero();
        }

        @Test
        @DisplayName("Les PV du château ne passent jamais sous zéro")
        void castleHpNeverGoesNegative() {
            state.castleHp = 3;
            enemyAtCastleGate(EnemyType.BOSS_WARLORD);

            step(1);

            assertThat(state.castleHp).isZero();
        }

        @Test
        @DisplayName("Défense du château : un tir sur l'ennemi le plus proche, puis un temps de recharge")
        void castleShootsNearestEnemyThenReloads() {
            LiveEnemy near = new LiveEnemy(EnemyType.TROLL, 17, 13, HUGE_HP);
            LiveEnemy far = new LiveEnemy(EnemyType.TROLL, 16, 13, HUGE_HP);
            near.pathIndex = state.path.size() - 3;
            far.pathIndex = state.path.size() - 4;
            state.enemies.addAll(List.of(far, near));

            step(1);
            int firstShot = damageTaken(near);
            step(5);
            int afterReload = damageTaken(near);
            step(1);

            assertThat(firstShot).isPositive();
            assertThat(afterReload).isEqualTo(firstShot);
            assertThat(damageTaken(near)).isEqualTo(2 * firstShot);
            assertThat(damageTaken(far)).isZero();
        }

        @Test
        @DisplayName("Ennemi achevé par la défense du château : compté comme tué, mais sans or (comme en solo)")
        void castleKill_givesNoGold() {
            LiveEnemy goblin = new LiveEnemy(EnemyType.GOBLIN, 17, 13, 1);
            goblin.pathIndex = state.path.size() - 3;
            state.enemies.add(goblin);

            step(1);

            assertThat(state.enemies).isEmpty();
            assertThat(state.enemiesKilled).isEqualTo(1);
            assertThat(state.gold).isEqualTo(250);
        }

        @Test
        @DisplayName("Mur : l'ennemi s'arrête devant, le démolit, puis repart")
        void wallBlocksUntilDestroyed() {
            Tower wall = towerAt(TowerType.WALL, 5, LANE_Y);
            LiveEnemy troll = enemyAt(EnemyType.TROLL, 4, HUGE_HP);

            step(1);
            assertThat(troll.x).isEqualTo(4);
            assertThat(wall.getHp()).isLessThan(wall.getMaxHp());

            step(wall.getMaxHp());
            assertThat(state.map.getTowerById(wall.getId())).isEmpty();
            assertThat(troll.pathIndex).isGreaterThan(5);
        }
    }

    @Nested
    @DisplayName("Tir des tours")
    class TowerFire {

        @BeforeEach
        void noSpawns() {
            suspendSpawns();
        }

        @Test
        @DisplayName("Ennemi tué : or versé, score augmenté et tir transmis pour l'affichage")
        void kill_givesGoldAndScore() {
            towerAt(TowerType.ARCHER, 5, 5);
            enemyAt(EnemyType.GOBLIN, 5, 1);

            step(1);

            assertThat(state.enemies).isEmpty();
            assertThat(state.gold).isEqualTo(250 + EnemyType.GOBLIN.goldReward);
            assertThat(state.enemiesKilled).isEqualTo(1);
            assertThat(state.shots).hasSize(1);
        }

        @Test
        @DisplayName("Tous les 50 ennemis tués, un bonus est offert")
        void fiftiethKill_grantsBonus() {
            towerAt(TowerType.ARCHER, 5, 5);
            state.killsSinceBonus = 48;

            enemyAt(EnemyType.GOBLIN, 5, 1);
            step(1);
            assertThat(state.pendingBonuses).isZero();

            enemyAt(EnemyType.GOBLIN, 5, 1);
            step(2); // un tick de recharge
            assertThat(state.pendingBonuses).isEqualTo(1);
            assertThat(state.killsSinceBonus).isZero();
        }

        @Test
        @DisplayName("Un ennemi hors de portée n'est pas visé")
        void outOfRange_isIgnored() {
            towerAt(TowerType.ARCHER, 5, 5);
            LiveEnemy orc = enemyAt(EnemyType.ORC, 12, HUGE_HP);

            step(3);

            assertThat(damageTaken(orc)).isZero();
            assertThat(state.shots).isEmpty();
        }

        @Test
        @DisplayName("L'Archer recharge entre deux tirs, le Mage frappe à chaque tick")
        void archerReloads_mageFiresContinuously() {
            Tower archer = towerAt(TowerType.ARCHER, 5, 5);
            LiveEnemy archerTarget = enemyAt(EnemyType.ORC, 5, HUGE_HP);
            Tower mage = towerAt(TowerType.MAGE, 13, 5);
            LiveEnemy mageTarget = enemyAt(EnemyType.ORC, 13, HUGE_HP);

            step(6);

            assertThat(damageTaken(archerTarget)).isEqualTo(3 * archer.getDamage()); // 0,6 tir par tick : un tick sur deux
            assertThat(damageTaken(mageTarget)).isEqualTo(6 * mage.getDamage());
        }

        @Test
        @DisplayName("Catapulte : plein dégât sur la cible, moitié autour, rien au-delà du rayon")
        void catapultSplashesAroundTarget() {
            Tower catapult = towerAt(TowerType.CATAPULT, 5, 5);
            LiveEnemy target = enemyAt(EnemyType.ORC, 5, HUGE_HP);
            LiveEnemy neighbour = enemyAt(EnemyType.ORC, 6, HUGE_HP);
            LiveEnemy distant = enemyAt(EnemyType.ORC, 8, HUGE_HP);

            step(1);

            assertThat(damageTaken(target)).isEqualTo(catapult.getDamage());
            assertThat(damageTaken(neighbour)).isEqualTo(catapult.getDamage() / 2);
            assertThat(damageTaken(distant)).isZero();
        }

        @Test
        @DisplayName("Chevalier noir : attire le tir de l'Archer sans dégât, seul le Mage le blesse")
        void darkKnight_onlyHurtByMage() {
            LiveEnemy knight = enemyAt(EnemyType.DARK_KNIGHT, 5, HUGE_HP);
            towerAt(TowerType.ARCHER, 5, 5);
            step(1);
            assertThat(state.shots).hasSize(1);
            assertThat(damageTaken(knight)).isZero();

            Tower mage = towerAt(TowerType.MAGE, 6, 5);
            step(1);
            assertThat(damageTaken(knight)).isEqualTo(mage.getDamage());
        }

        @Test
        @DisplayName("Baliste : vise l'ennemi massif avant un gobelin plus proche, avec dégâts doublés")
        void ballistaPrefersHeavyTargets() {
            Tower ballista = towerAt(TowerType.BALLISTA, 5, 5);
            LiveEnemy goblin = enemyAt(EnemyType.GOBLIN, 5, HUGE_HP);
            LiveEnemy troll = enemyAt(EnemyType.TROLL, 8, HUGE_HP);

            step(1);

            assertThat(damageTaken(goblin)).isZero();
            assertThat(damageTaken(troll)).isEqualTo(2 * ballista.getDamage());
        }

        @ParameterizedTest(name = "{0} vise l''ennemi parti de x = {1}")
        @CsvSource({"CLOSEST, 5", "FIRST, 7", "STRONGEST, 3"})
        @DisplayName("Le mode de ciblage choisi par le joueur désigne la cible")
        void targetingModeSelectsEnemy(TargetingMode mode, int expectedX) {
            towerAt(TowerType.ARCHER, 5, 5).setTargetingMode(mode);
            LiveEnemy strongest = enemyAt(EnemyType.ORC, 3, 3000);
            LiveEnemy closest = enemyAt(EnemyType.ORC, 5, 2000);
            LiveEnemy first = enemyAt(EnemyType.ORC, 7, 1000);

            step(1);

            assertThat(List.of(strongest, closest, first))
                    .filteredOn(enemy -> damageTaken(enemy) > 0)
                    .singleElement()
                    .satisfies(hit -> assertThat(hit.pathIndex).isEqualTo(expectedX));
        }
    }

    @Nested
    @DisplayName("Ennemis qui attaquent les tours")
    class Siege {

        @BeforeEach
        void noSpawns() {
            suspendSpawns();
        }

        @Test
        @DisplayName("Sapeur : quitte la route, détruit la tour, puis reprend son chemin")
        void sapperDestroysTowerThenResumesPath() {
            Tower tower = towerAt(TowerType.ARCHER, 5, 5);
            LiveEnemy sapper = enemyAt(EnemyType.SAPEUR, 5, HUGE_HP);

            step(5);
            assertThat(sapper.y).isGreaterThan(LANE_Y);

            step(60);
            assertThat(state.map.getTowerById(tower.getId())).isEmpty();
            double xAfterSiege = sapper.x;
            step(20);
            assertThat(sapper.x).isGreaterThan(xAfterSiege);
            assertThat(sapper.y).isCloseTo(LANE_Y, within(0.2));
        }

        @Test
        @DisplayName("Démon de givre : use la tour la plus proche sans s'arrêter")
        void chariotDamagesTowerWhileMoving() {
            Tower tower = towerAt(TowerType.ARCHER, 5, 5);
            LiveEnemy chariot = enemyAt(EnemyType.CHARIOT, 5, HUGE_HP);

            step(4);

            assertThat(tower.getMaxHp() - tower.getHp()).isEqualTo(4 * EnemyType.CHARIOT.ray.damagePerTick());
            assertThat(chariot.x).isGreaterThan(5);
            // Un seul trait sur le dernier tick, avec la bonne origine et la bonne cible.
            assertThat(state.sieges).singleElement().satisfies(hit -> {
                assertThat(hit.enemyId()).isEqualTo(chariot.id);
                assertThat(hit.x()).isEqualTo(chariot.x);
                assertThat(hit.tx()).isEqualTo((double) tower.getX());
                assertThat(hit.ty()).isEqualTo((double) tower.getY());
                assertThat(hit.kind().name()).isEqualTo("RAY");
            });
        }

        @Test
        @DisplayName("Boss : sa pulsation soigne ses alliés, abîme la tour et l'empêche de tirer un moment")
        void bossPulse_healsAlliesAndStunsTowers() {
            Tower mage = towerAt(TowerType.MAGE, 5, 5);
            LiveEnemy boss = enemyAt(EnemyType.BOSS_WARLORD, 4, HUGE_HP);
            LiveEnemy ally = enemyAt(EnemyType.TROLL, 6, 1000);
            ally.hp = 500;
            state.bossCooldowns.put(boss.id, 1);

            step(1);

            assertThat(state.sieges).anyMatch(hit -> hit.kind().name().equals("AURA") && hit.radius() == boss.type.auraRadius);
            assertThat(state.sieges).anyMatch(hit -> hit.kind().name().equals("BURST") && hit.radius() == boss.type.aoeRadius);
            assertThat(ally.hp).isEqualTo(500 + (int) (1000 * EnemyType.BOSS_WARLORD.auraHealRatio));
            assertThat(mage.getHp()).isLessThanOrEqualTo(mage.getMaxHp() - EnemyType.BOSS_WARLORD.aoeDamage);
            assertThat(state.towerStuns).containsKey(mage.getId());

            step(EnemyType.BOSS_WARLORD.stunDurationTicks - 1);
            assertThat(state.shots).isEmpty();
            step(1);
            assertThat(state.shots).isNotEmpty();
        }
    }
}
