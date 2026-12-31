package com.kcdformes.balance;

import com.kcdformes.domain.model.SeuilSolkar;
import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Game;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.model.MembreSolkar;
import com.kcdformes.domain.model.Position;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.model.Tower;
import com.kcdformes.domain.model.TowerType;
import com.kcdformes.domain.model.Wave;
import com.kcdformes.domain.service.CombatHeros;
import com.kcdformes.domain.service.DragonSolaire;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.PathfindingService;
import com.kcdformes.domain.service.WaveFactory;
import com.kcdformes.domain.service.WaveSimulationService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Tag;
import org.junit.jupiter.api.Test;

import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Harnais d'équilibrage : joue des parties complètes (jusqu'à MAX_WAVE vagues)
 * contre des setups de tours de référence pilotés par un bot d'achat simple,
 * sur plusieurs seeds, et imprime des métriques agrégées (vague de mort
 * médiane, taux de survie aux paliers, tours perdues, or final).
 *
 * OBJECTIF : transformer chaque passe d'équilibrage (PV du boss, goldReward,
 * cadences...) en résultat MESURABLE — lancer ce test avant/après un
 * ajustement montre immédiatement son effet réel, sans jouer des parties à la
 * main. Ce n'est PAS un test de comportement : les tests de comportement
 * vivent dans WaveSimulationServiceTest / WaveFactoryTest.
 *
 * Les assertions sont volontairement lâches (invariants grossiers qui ne
 * doivent JAMAIS casser, quel que soit le tuning) : le produit principal est
 * le rapport imprimé sur stdout.
 *
 * Usage ciblé : ./mvnw test -Dtest=BalanceHarnessTest
 */
@Tag("balance")
class BalanceHarnessTest {

    // --- Constantes répliquées de la couche application (GameService) ---
    // Dupliquées sciemment : le domaine ne doit pas dépendre de l'application,
    // et le harnais simule le contexte économique que GameService fournit en
    // production. Si ces valeurs changent dans GameService, les mettre à jour ici.
    private static final int STARTING_GOLD = 250;
    private static final int BONUS_MILESTONE_INTERVAL = 5;
    private static final int GOLD_INJECTION_PER_WAVE = 40;
    private static final int CASTLE_MAX_HP = 100;

    /** Nombre de vagues maximum par run : au-delà, le run est considéré "survécu". */
    private static final int MAX_WAVE = 40;
    /** Nombre de parties simulées par setup — assez pour lisser l'aléa des seeds. */
    private static final int RUNS_PER_SETUP = 20;

    /** Emplacement d'une tour dans un setup : le bot l'achète (et la rachète si détruite) dès qu'il a l'or. */
    private record Placement(TowerType type, int x, int y) {}

    /**
     * Un setup de référence : des emplacements achetés dans l'ordre de la liste
     * (l'ordre est donc un choix de build), puis des améliorations jusqu'à
     * targetLevel avec l'or restant.
     */
    private record Setup(String name, List<Placement> placements, int targetLevel) {}

    /**
     * Résultat d'un run : deathWave = vague où le château tombe, ou maxWave + 1 si
     * survécu. hpByWave / towersLostByWave / castleDamageByWave (indexés par
     * numéro de vague - 1) tracent le déroulé pour localiser la vague qui tue,
     * pas seulement quand on meurt. castleDamageByWave est mesuré directement
     * (SimulationResult.castleDamageTaken) plutôt que dérivé de hpByWave : les
     * réparations de palier faussent les deltas de PV.
     */
    private record RunResult(int deathWave, int towersLost, int towersLostOnBossWaves, int finalGold,
                             List<Integer> hpByWave, List<Integer> towersLostByWave,
                             List<Integer> castleDamageByWave) {}

    // --- Setups de référence ---
    // Chemin : ligne y=7 de (0,7) à (19,7). COULOIR STRICT (GAME_DESIGN 2.6) :
    // la bande y=6..8 est inconstructible — les tours sont donc posées en
    // y=5/y=9, les emplacements légaux les plus proches du chemin (distance 2,
    // à portée : Archer 3.0, Mage 2.5, Catapulte 4.0, Baliste 5.0).
    // "sans-tours" sert de plancher de référence pour les assertions : tout
    // vrai setup doit faire strictement mieux que lui.
    private static final Setup BASELINE = new Setup("sans-tours", List.of(), 1);

    // Placements calés sur le chemin serpentin (voir la map serpentine plus bas
    // et GameService.createGame) : les tours occupent les deux bandes
    // constructibles entre les voies — rangs 4-5 (couvrent la voie haute row2 +
    // la médiane row7) et rangs 9-10 (couvrent la médiane + la voie basse row12).
    private static final Setup ECO_ARCHERS = new Setup("eco-archers", List.of(
            new Placement(TowerType.ARCHER, 4, 6),
            new Placement(TowerType.ARCHER, 9, 6),
            new Placement(TowerType.ARCHER, 14, 6),
            new Placement(TowerType.ARCHER, 6, 10),
            new Placement(TowerType.ARCHER, 11, 10),
            new Placement(TowerType.ARCHER, 16, 10)
    ), 3);

    private static final Setup MIXTE = new Setup("mixte", List.of(
            new Placement(TowerType.ARCHER, 4, 6),
            new Placement(TowerType.MAGE, 9, 6),
            new Placement(TowerType.CATAPULT, 14, 6),
            new Placement(TowerType.ARCHER, 7, 10),
            new Placement(TowerType.MAGE, 12, 10)
    ), 3);

    private static final Setup PREMIUM = new Setup("premium", List.of(
            new Placement(TowerType.ARCHER, 4, 6),
            new Placement(TowerType.CATAPULT, 9, 6),
            new Placement(TowerType.BALLISTA, 14, 6),
            new Placement(TowerType.MAGE, 11, 10),
            new Placement(TowerType.BALLISTA, 6, 10)
    ), 3);

    /**
     * Setup du scénario boss (voir bossImpactReport) : défense dense et mixte,
     * pensée pour être installée en quasi-totalité dès les premières vagues
     * grâce à l'or de départ enrichi — le but est d'atteindre les vagues à boss
     * de façon fiable pour mesurer LE BOSS, pas l'économie ni la survie.
     */
    private static final Setup FORTRESS = new Setup("forteresse", List.of(
            new Placement(TowerType.ARCHER, 4, 5),
            new Placement(TowerType.MAGE, 7, 6),
            new Placement(TowerType.CATAPULT, 10, 6),
            new Placement(TowerType.BALLISTA, 13, 6),
            new Placement(TowerType.ARCHER, 6, 5),
            new Placement(TowerType.MAGE, 11, 5),
            new Placement(TowerType.BALLISTA, 5, 10),
            new Placement(TowerType.MAGE, 8, 10),
            new Placement(TowerType.ARCHER, 11, 10),
            new Placement(TowerType.CATAPULT, 14, 10),
            new Placement(TowerType.ARCHER, 9, 11),
            new Placement(TowerType.ARCHER, 15, 11)
    // targetLevel 5 (vs 3 pour les setups économiques) : première mesure à 3,
    // la forteresse mourait v14 (churn 4-5 tours/vague dès v10) sans jamais
    // approcher le double-boss de la v20 — la survie profonde passe par des
    // upgrades hauts, pas par plus de tours.
    ), 5);

    private final WaveFactory waveFactory = new WaveFactory();
    private final WaveSimulationService simulationService =
            new WaveSimulationService(new PathfindingService());

    @Test
    @DisplayName("Rapport d'équilibrage : chaque setup de référence survit strictement mieux que sans tours")
    void balanceReport() {
        List<Setup> setups = List.of(BASELINE, ECO_ARCHERS, MIXTE, PREMIUM);

        System.out.printf("%n=== Harnais d'équilibrage — %d runs/setup, max %d vagues ===%n",
                RUNS_PER_SETUP, MAX_WAVE);
        System.out.printf("%-12s %-18s %-9s %-9s %-9s %-14s %-10s%n",
                "Setup", "Mort méd/min/max", "Survie@10", "@20", "@30", "Tours perdues", "Or final");

        int baselineMedian = -1;
        for (Setup setup : setups) {
            List<RunResult> results = new ArrayList<>();
            for (int seedIndex = 0; seedIndex < RUNS_PER_SETUP; seedIndex++) {
                results.add(runGame(setup, seedIndex * 1_000_003L));
            }
            printAggregates(setup, results);
            printWaveTrace(setup, results);

            int median = medianDeathWave(results);
            if (setup == BASELINE) {
                baselineMedian = median;
                // Invariant absolu : sans aucune tour, aucun or n'est jamais gagné
                // et le château doit tomber très vite. Si ça casse, ce n'est pas
                // un problème d'équilibrage mais un bug de simulation.
                assertThat(median).as("sans tours, le château doit tomber rapidement").isLessThanOrEqualTo(5);
            } else {
                // Invariant volontairement lâche, insensible au tuning : un vrai
                // setup doit toujours faire strictement mieux que ne rien poser.
                assertThat(median)
                        .as("le setup %s doit survivre plus longtemps que sans tours", setup.name())
                        .isGreaterThan(baselineMedian);
            }
        }
    }

    /**
     * Scénario dédié au boss : le rapport général (balanceReport) mesure mal le
     * Warlord parce que trop peu de runs l'atteignent avec une défense digne de
     * ce nom. Ici : or de départ enrichi (défense FORTRESS installée d'emblée),
     * et métriques PAR VAGUE autour des paliers 10/20/30 — dégâts au château et
     * tours perdues d'une vague à boss, comparés à ses voisines directes. C'est
     * ce tableau qui dit si un ajustement du boss (PV, pulse, stun, rayon) le
     * rend plus ou moins cher à encaisser, indépendamment du reste du tuning.
     */
    @Test
    @DisplayName("Rapport boss : impact mesuré des vagues à Warlord sur une défense installée")
    void bossImpactReport() {
        // 5000 (vs 2000 en première mesure) : finance les upgrades niveau 5 —
        // nécessaire pour que la fenêtre v18-22 (double-boss) soit peuplée.
        int startingGold = 5000;
        int maxWave = 32;

        List<RunResult> results = new ArrayList<>();
        for (int seedIndex = 0; seedIndex < RUNS_PER_SETUP; seedIndex++) {
            results.add(runGame(FORTRESS, seedIndex * 1_000_003L, startingGold, maxWave));
        }

        System.out.printf("%n=== Rapport boss — setup forteresse, or de départ %d, %d runs ===%n",
                startingGold, RUNS_PER_SETUP);
        System.out.printf("%-14s %-22s %-20s %-14s%n",
                "Vague", "Dégâts château (méd)", "Tours perdues (moy)", "Runs présents");

        // 13-17 : la zone de mort observée de la forteresse — fenêtre de
        // diagnostic pour comprendre CE QUI tue (dégâts château = fuite de
        // piétaille ; tours perdues = churn de siège), pas seulement quand.
        int[][] windows = { {8, 12}, {13, 17}, {18, 22}, {28, 32} };
        for (int[] window : windows) {
            for (int wave = window[0]; wave <= window[1]; wave++) {
                final int w = wave;
                List<RunResult> present = results.stream()
                        .filter(r -> w <= r.castleDamageByWave().size())
                        .toList();
                if (present.isEmpty()) {
                    continue;
                }
                List<Integer> damages = present.stream()
                        .map(r -> r.castleDamageByWave().get(w - 1)).sorted().toList();
                double avgLost = present.stream()
                        .mapToInt(r -> r.towersLostByWave().get(w - 1)).average().orElse(0);

                System.out.printf("%-14s %-22d %-20.1f %d/%d%n",
                        "v" + w + (w % 10 == 0 ? " (BOSS)" : ""),
                        damages.get(damages.size() / 2), avgLost,
                        present.size(), results.size());
            }
            System.out.println();
        }

        // Trace PV/tours complète de la forteresse : mêmes lignes que le rapport
        // général, pour voir la forme de l'effondrement.
        printWaveTrace(FORTRESS, results);

        List<Integer> deaths = results.stream().map(RunResult::deathWave).sorted().toList();
        int medianDeath = deaths.get(deaths.size() / 2);
        System.out.printf("Survie : @10 %s  @20 %s  @30 %s — mort méd. %s%n",
                pctSurvived(deaths, 10), pctSurvived(deaths, 20), pctSurvived(deaths, 30),
                // fmtWave compare au MAX_WAVE global (40) : ce scénario s'arrête
                // à maxWave (32), on formate donc localement.
                medianDeath > maxWave ? ">" + maxWave : String.valueOf(medianDeath));

        // Invariant lâche : le scénario n'a d'intérêt que si la forteresse
        // atteint le premier boss dans la majorité des runs. S'il casse, ce
        // n'est pas le boss qu'il faut regarder mais la défense de référence
        // (ou un rééquilibrage global qui a tout durci).
        long reachedBoss = deaths.stream().filter(d -> d >= 10).count();
        assertThat(reachedBoss)
                .as("la forteresse doit atteindre la vague 10 dans la majorité des runs")
                .isGreaterThanOrEqualTo(results.size() / 2L);
    }

    /** Joue une partie complète avec le bot d'achat et l'économie de production. */
    private RunResult runGame(Setup setup, long seed) {
        return runGame(setup, seed, STARTING_GOLD, MAX_WAVE);
    }

    /**
     * Variante paramétrée : le scénario boss (voir bossImpactReport) démarre
     * avec un or de départ artificiellement élevé pour garantir une défense
     * installée dès les premières vagues — on ne mesure pas l'économie, on
     * mesure le boss.
     */
    private RunResult runGame(Setup setup, long seed, int startingGold, int maxWave) {
        // Même chemin serpentin que la production (voir GameService.createGame).
        GameMap map = new GameMap(20, 15, List.of(
                new Position(0, 3), new Position(17, 3), new Position(17, 8),
                new Position(2, 8), new Position(2, 13), new Position(19, 13)));
        int gold = startingGold;
        int castleHp = CASTLE_MAX_HP;
        int towersLost = 0;
        int towersLostOnBossWaves = 0;
        List<Integer> hpByWave = new ArrayList<>();
        List<Integer> towersLostByWave = new ArrayList<>();
        List<Integer> castleDamageByWave = new ArrayList<>();

        for (int waveNumber = 1; waveNumber <= maxWave; waveNumber++) {
            gold = buyAndUpgrade(setup, map, gold);

            Wave wave = waveFactory.createWave(waveNumber, map.getPathStart(), seed);
            wave.start();

            // Même convention que GameService.startWave : le Castle domaine est
            // reconstruit à chaque vague à partir des PV persistés.
            Castle castle = new Castle(UUID.randomUUID(), UUID.randomUUID(), "harness",
                    castleHp, CASTLE_MAX_HP, 1);
            WaveSimulationService.SimulationResult result = simulationService.simulate(map, wave, castle);

            int lost = (int) result.ticks().stream()
                    .mapToLong(t -> t.destroyedTowers().size()).sum();
            towersLost += lost;
            towersLostByWave.add(lost);
            if (waveNumber % 10 == 0) {
                towersLostOnBossWaves += lost;
            }

            gold += result.goldEarned();
            castleHp = castle.getHp();
            hpByWave.add(castleHp);
            castleDamageByWave.add(result.castleDamageTaken());

            if (castle.isDestroyed()) {
                return new RunResult(waveNumber, towersLost, towersLostOnBossWaves, gold,
                        hpByWave, towersLostByWave, castleDamageByWave);
            }

            // Palier de bonus : même heuristique qu'un joueur raisonnable —
            // survie d'abord (château), résilience ensuite (tours), or sinon.
            if (waveNumber % BONUS_MILESTONE_INTERVAL == 0) {
                if (castleHp < CASTLE_MAX_HP / 2) {
                    castleHp = CASTLE_MAX_HP;
                } else if (map.getTowers().stream().anyMatch(t -> t.getHp() < t.getMaxHp())) {
                    map.getTowers().forEach(Tower::repair);
                } else {
                    gold += waveNumber * GOLD_INJECTION_PER_WAVE;
                }
            }
        }

        return new RunResult(maxWave + 1, towersLost, towersLostOnBossWaves, gold,
                hpByWave, towersLostByWave, castleDamageByWave);
    }

    /**
     * Bot d'achat : (1) pose — ou repose, après destruction par Sapeur/Boss —
     * les emplacements du setup dans l'ordre, tant que l'or suffit ; puis
     * (2) améliore la tour la moins chère à améliorer, jusqu'à targetLevel.
     * Volontairement simple : le but est un comportement REPRODUCTIBLE d'une
     * exécution à l'autre, pas un joueur optimal.
     */
    private int buyAndUpgrade(Setup setup, GameMap map, int gold) {
        for (Placement placement : setup.placements()) {
            if (map.getTowerAt(placement.x(), placement.y()).isPresent()) {
                continue;
            }
            if (gold < placement.type().baseCost) {
                break; // achats dans l'ordre du build : on ne saute pas un slot trop cher
            }
            map.placeTower(new Tower(placement.type(), placement.x(), placement.y()));
            gold -= placement.type().baseCost;
        }

        while (true) {
            Tower cheapest = map.getTowers().stream()
                    .filter(t -> t.getLevel() < setup.targetLevel() && !t.isMaxLevel())
                    .min(Comparator.comparingInt(Tower::getUpgradeCost))
                    .orElse(null);
            if (cheapest == null || gold < cheapest.getUpgradeCost()) {
                return gold;
            }
            gold -= cheapest.getUpgradeCost();
            cheapest.upgrade();
        }
    }

    // --- Agrégation et affichage ---

    private void printAggregates(Setup setup, List<RunResult> results) {
        List<Integer> deaths = results.stream().map(RunResult::deathWave).sorted().toList();
        int min = deaths.get(0);
        int max = deaths.get(deaths.size() - 1);
        int median = medianDeathWave(results);

        double avgTowersLost = results.stream().mapToInt(RunResult::towersLost).average().orElse(0);
        double avgBossLost = results.stream().mapToInt(RunResult::towersLostOnBossWaves).average().orElse(0);
        List<Integer> golds = results.stream().map(RunResult::finalGold).sorted().toList();
        int medianGold = golds.get(golds.size() / 2);

        System.out.printf("%-12s %-18s %-9s %-9s %-9s %-14s %-10d%n",
                setup.name(),
                fmtWave(median) + "/" + fmtWave(min) + "/" + fmtWave(max),
                pctSurvived(deaths, 10), pctSurvived(deaths, 20), pctSurvived(deaths, 30),
                String.format("%.1f (boss %.1f)", avgTowersLost, avgBossLost),
                medianGold);
    }

    /**
     * Trace vague par vague : PV médians du château (les runs déjà morts comptent
     * à 0, donc la médiane à 0 = la moitié des runs sont morts à ce stade) et
     * tours perdues en moyenne sur cette vague — pour repérer LA vague qui tue
     * (chute brutale des PV) et celle où la pression de siège explose, plutôt
     * que de ne connaître que la vague de mort finale.
     */
    private void printWaveTrace(Setup setup, List<RunResult> results) {
        int lastWave = results.stream().mapToInt(r -> r.hpByWave().size()).max().orElse(0);

        StringBuilder hpLine = new StringBuilder("    PV château (méd) : ");
        StringBuilder lostLine = new StringBuilder("    Tours perdues/vague : ");
        for (int w = 0; w < lastWave; w++) {
            final int wave = w;
            List<Integer> hps = results.stream()
                    .map(r -> wave < r.hpByWave().size() ? r.hpByWave().get(wave) : 0)
                    .sorted().toList();
            double avgLost = results.stream()
                    .mapToInt(r -> wave < r.towersLostByWave().size() ? r.towersLostByWave().get(wave) : 0)
                    .average().orElse(0);
            hpLine.append(String.format("v%d:%d ", w + 1, hps.get(hps.size() / 2)));
            lostLine.append(String.format("v%d:%.1f ", w + 1, avgLost));
        }
        System.out.println(hpLine);
        System.out.println(lostLine);
    }

    private int medianDeathWave(List<RunResult> results) {
        List<Integer> sorted = results.stream().map(RunResult::deathWave).sorted().toList();
        return sorted.get(sorted.size() / 2);
    }

    /** MAX_WAVE + 1 = le run a survécu jusqu'au bout : affiché ">MAX_WAVE" plutôt qu'une fausse vague de mort. */
    private String fmtWave(int deathWave) {
        return deathWave > MAX_WAVE ? ">" + MAX_WAVE : String.valueOf(deathWave);
    }

    private String pctSurvived(List<Integer> deaths, int wave) {
        long survived = deaths.stream().filter(d -> d > wave).count();
        return Math.round(100.0 * survived / deaths.size()) + "%";
    }

    @Test
    @DisplayName("PV du palais après dix vagues à Solkar avec et sans sortie, sans réparation")
    void bilanSolkar() {
        var cases = new PathfindingService().buildableCells(MapCatalog.buildMap("desert"));
        Setup dense = new Setup("archers-denses", List.of(5, 6, 10, 11).stream()
                .flatMap(y -> java.util.stream.IntStream.rangeClosed(5, 14)
                        .mapToObj(x -> new Placement(TowerType.ARCHER, x, y))).toList(), 5);
        // Les chevaliers noirs traversent les lignes d’archers. Un mage sur trois cases
        // mesure l’effet d’une réponse à leur armure à budget de départ identique.
        Setup renforce = new Setup("archers-et-mages", dense.placements().stream()
                .map(p -> p.x() % 3 == 0 ? new Placement(TowerType.MAGE, p.x(), p.y()) : p).toList(), 5);
        for (Setup modele : List.of(BASELINE, ECO_ARCHERS, MIXTE, dense, renforce)) {
            // Les anciens plans du harnais précèdent les zones réservées autour des entrées.
            Setup setup = new Setup(modele.name(), modele.placements().stream()
                    .filter(p -> cases.contains(new Position(p.x(), p.y()))).toList(), modele.targetLevel());
            assertThat(setup.placements()).allMatch(p -> cases.contains(new Position(p.x(), p.y())));
            for (var difficulte : List.of(Difficulte.FACILE, Difficulte.NORMAL)) {
                mesurerEscouade(setup, false, difficulte);
                if (setup.name().equals("archers-et-mages")) {
                    for (int masque = 1; masque < 8; masque++) {
                        mesurerBlessures(setup, difficulte, masque, false);
                        mesurerBlessures(setup, difficulte, masque, true);
                    }
                }
                if (setup.name().equals("archers-et-mages")) mesurerEscouade(setup, true, difficulte);
            }
            mesurerSolkar(setup, false, ProfilHeros.ZAHIR);
            mesurerSolkar(setup, true, ProfilHeros.ZAHIR);
            mesurerSolkar(setup, true, ProfilHeros.IDRISS);
        }
    }

    private void mesurerSolkar(Setup setup, boolean sorties, ProfilHeros profil) {
        List<Integer> dernieres = new ArrayList<>();
        List<Integer> bilans = new ArrayList<>();
        for (long seed = 0; seed < RUNS_PER_SETUP; seed++) {
            GameMap carte = MapCatalog.buildMap("desert");
            Castle palais = new Castle(UUID.randomUUID(), "Solkar");
            int or = Game.STARTING_GOLD;
            Recrue recrue = Recrue.nouvelle(profil);
            for (int numero = 1; numero <= 10 && !palais.isDestroyed(); numero++) {
                or = buyAndUpgrade(setup, carte, or);
                Wave vague = waveFactory.createWave(numero, List.of(carte.getPathStart()), seed,
                        Game.ModePartie.HISTOIRE);
                vague.start();
                Ordre ordre = sorties && recrue.indisponibilite() == 0 ? Ordre.DEPLOYER : Ordre.RESTER_AU_PALAIS;
                var bilan = simulationService.simulerCampagne(carte, vague, palais, profil,
                        ordre, recrue, Difficulte.NORMAL);
                or += bilan.vague().goldEarned();
                recrue = bilan.recrue();
                if (palais.isDestroyed() || numero == 10) {
                    dernieres.add(numero);
                }
            }
            bilans.add(palais.getHp());
        }
        System.out.printf("Solkar %s %s : %d/%d palais debout, PV %s, dernières vagues %s%n", setup.name(),
                sorties ? profil.id() : "palais",
                bilans.stream().filter(pv -> pv > 0).count(), RUNS_PER_SETUP, bilans, dernieres);
        assertThat(bilans).allMatch(pv -> pv >= 0 && pv <= Castle.MAX_HP);
    }

    private void mesurerEscouade(Setup setup, boolean tenir, Difficulte difficulte) {
        int[] durees = new int[10];
        int[] gains = new int[10];
        int[] tirs = new int[10];
        int[] essaisParVague = new int[10];
        int[] palaisDebout = new int[10];
        int[] disponibles = new int[10];
        int eclipses = 0;
        int triosComplets = 0;
        int[] fermetures = new int[10];
        var siege = new MesureSiege();
        for (long seed = 0; seed < RUNS_PER_SETUP; seed++) {
            GameMap carte = MapCatalog.buildMap("desert");
            Castle palais = new Castle(UUID.randomUUID(), "Solkar");
            int or = Game.STARTING_GOLD;
            var seuil = SeuilSolkar.INTACT;
            var equipe = MembreSolkar.PROFILS.stream()
                    .map(p -> new MembreSolkar(Recrue.nouvelle(p), Ordre.DEPLOYER)).toList();
            for (int i = 0; i < 10 && !palais.isDestroyed(); i++) {
                or = buyAndUpgrade(setup, carte, or);
                var ordres = equipe.stream().map(m -> {
                    if (m.etat().indisponibilite() != 0) return m.commander(Ordre.RESTER_AU_PALAIS);
                    return m.commander(tenir && m.etat().progression() != null ? Ordre.TENIR : Ordre.DEPLOYER);
                }).toList();
                var vague = waveFactory.createWave(i + 1, List.of(carte.getPathStart()), seed, Game.ModePartie.HISTOIRE, difficulte);
                vague.start();
                int avant = carte.getTowers().size();
                var resultat = simulationService.simulerEscouade(carte, vague, palais, ordres, difficulte, seuil);
                if (vague.getNumber() == 10) siege.ajouter(avant, carte, resultat);
                essaisParVague[i]++;
                durees[i] += resultat.vague().ticks().size();
                gains[i] += resultat.vague().goldEarned();
                tirs[i] += resultat.vague().ticks().stream().mapToInt(t -> t.damageEvents().size()).sum();
                or += resultat.vague().goldEarned();
                equipe = resultat.membres();
                seuil = resultat.seuil();
                if (resultat.heros().stream().anyMatch(t -> t.eclipse() != null
                        && t.eclipse().phase() == CombatHeros.Phase.LAMES)) {
                    eclipses++;
                }
                if (!palais.isDestroyed()) palaisDebout[i]++;
                disponibles[i] += (int) equipe.stream().filter(m -> m.etat().pv() > 0).count();
                if (seuil.ferme() && !palais.isDestroyed() && equipe.stream().allMatch(m -> m.etat().pv() > 0)) {
                    triosComplets++;
                }
                if (seuil.ferme() && !palais.isDestroyed()) {
                    fermetures[i]++;
                    break;
                }
                if (i < 2) {
                    assertThat(palais.getHp()).isEqualTo(Castle.MAX_HP);
                    assertThat(equipe).allMatch(m -> m.etat().pv() > 0);
                }
            }
        }
        if (!tenir && setup.name().equals("archers-et-mages")) {
            for (int i = 0; i < essaisParVague.length; i++) {
                int n = essaisParVague[i];
                if (n == 0) continue;
                System.out.printf("Rythme %s v%d (%d) : %.1f s, %.1f or, %.1f impacts des tours%n",
                        difficulte, i + 1, n, 0.12 * durees[i] / n, (double) gains[i] / n, (double) tirs[i] / n);
            }
        }
        siege.afficher(difficulte + " " + setup.name() + (tenir ? " tenir" : " avancer"));
        System.out.printf("Escouade %s : palais %s, disponibles %s, éclipses %d, trios complets %d, fermetures %s%n",
                difficulte + " " + setup.name() + (tenir ? " tenir" : " avancer"),
                java.util.Arrays.toString(palaisDebout), java.util.Arrays.toString(disponibles), eclipses, triosComplets, java.util.Arrays.toString(fermetures));
    }

    // Cohorte commune : même palais, mêmes tours, mêmes PV et même première borne brisée.
    // Les seules différences sont les chutes imposées au bilan 8 et leur convalescence.
    private void mesurerBlessures(Setup setup, Difficulte difficulte, int masque, boolean attendreBriseur) {
        int victoires = 0;
        int palaisDebout = 0;
        int essais = 0;
        int[] vie = new int[3];
        int[] chutes = new int[3];
        var siege = new MesureSiege();
        // Même sélection pour chaque groupe : seules les huit vagues précédant
        // les blessures déterminent l’admissibilité, jamais l’issue du siège.
        for (long seed = 0; seed < 100 && essais < RUNS_PER_SETUP; seed++) {
            var carte = MapCatalog.buildMap("desert");
            var palais = new Castle(UUID.randomUUID(), "Solkar");
            int or = Game.STARTING_GOLD;
            var equipe = MembreSolkar.PROFILS.stream()
                    .map(p -> new MembreSolkar(Recrue.nouvelle(p), Ordre.DEPLOYER)).toList();
            var seuil = SeuilSolkar.INTACT;
            for (int numero = 1; numero <= 10 && !palais.isDestroyed(); numero++) {
                if (numero == 9) {
                    if (equipe.stream().anyMatch(m -> m.etat().pv() == 0)) break;
                    if (attendreBriseur && seuil.frappes() != 2) break;

                    essais++;
                    var survivants = new ArrayList<MembreSolkar>();
                    for (int i = 0; i < equipe.size(); i++) {
                        var membre = equipe.get(i);
                        vie[i] += membre.etat().pv();
                        if ((masque & (1 << i)) == 0) {
                            var blessure = new Recrue(membre.profil().id(), 0, null,
                                    membre.etat().xp() - 1, difficulte.vaguesAbsence(), true);
                            membre = membre.apresVague(blessure);
                        }
                        survivants.add(membre);
                    }
                    equipe = survivants;
                }
                or = buyAndUpgrade(setup, carte, or);
                // Synchroniser la seconde borne pour conserver les mêmes vingt cartes et affronter le Briseur.
                var marche = attendreBriseur && numero == 8 && seuil.frappes() == 2 ? Ordre.TENIR : Ordre.DEPLOYER;
                var ordres = equipe.stream().map(m -> m.commander(m.etat().indisponibilite() == 0
                        ? marche : Ordre.RESTER_AU_PALAIS)).toList();
                var vague = waveFactory.createWave(numero, List.of(carte.getPathStart()), seed,
                        Game.ModePartie.HISTOIRE, difficulte);
                vague.start();
                int avant = carte.getTowers().size();
                var resultat = simulationService.simulerEscouade(carte, vague, palais, ordres, difficulte, seuil);
                if (vague.getNumber() == 10) siege.ajouter(avant, carte, resultat);
                equipe = resultat.membres();
                seuil = resultat.seuil();
                or += resultat.vague().goldEarned();
                if (numero >= 9) {
                    for (int i = 0; i < equipe.size(); i++) {
                        if ((masque & (1 << i)) != 0 && ordres.get(i).etat().pv() > 0
                                && equipe.get(i).etat().pv() == 0) chutes[i]++;
                    }
                    if (seuil.ferme() || numero == 10) {
                        if (!palais.isDestroyed()) {
                            palaisDebout++;
                            if (seuil.ferme()) victoires++;
                        }
                        break;
                    }
                }
            }
        }
        assertThat(essais).isEqualTo(RUNS_PER_SETUP);
        String scenario = attendreBriseur ? "Seconde borne" : "Avance directe";
        siege.afficher(scenario + " " + difficulte + " groupe " + masque);
        System.out.printf("%s %s %s : %d/%d, palais %d, PV cumulés %s, chutes %s%n", scenario, difficulte,
                MembreSolkar.PROFILS.stream().filter(p -> (masque & (1 << MembreSolkar.PROFILS.indexOf(p))) != 0)
                        .map(ProfilHeros::id).toList(),
                victoires, RUNS_PER_SETUP, palaisDebout, java.util.Arrays.toString(vie), java.util.Arrays.toString(chutes));
    }

    /** Les tours perdues avant la dixième vague ne figurent pas dans le dénominateur. */
    private static final class MesureSiege {
        private int vagues;
        private int combats;
        private int tours;
        private int pertes;
        private int toursAuSeuil;
        private int pertesAuSeuil;
        private int combatsAvecPerte;
        private int sansDefense;
        private int frappesBriseur;
        private int victimesBriseur;
        private int toursFragiles;
        private int passagesPalais;

        void ajouter(int avant, GameMap carte, WaveSimulationService.ResultatEscouade bilan) {
            vagues++;
            tours += avant;
            int detruites = avant - carte.getTowers().size();
            pertes += detruites;
            if (avant > 0 && detruites == avant) sansDefense++;
            int debut = bilan.dragon().stream().filter(e -> e.phase() == DragonSolaire.Phase.ALERTE)
                    .mapToInt(DragonSolaire.Evenement::tick).findFirst().orElse(0);
            int fin = bilan.dragon().stream().filter(e -> switch (e.phase()) {
                case FRAPPE, RUPTURE, FERMETURE -> true;
                default -> false;
            }).mapToInt(DragonSolaire.Evenement::tick).findFirst().orElse(debut + 24);
            var briseur = bilan.vague().ticks().stream().flatMap(t -> t.enemies().stream())
                    .filter(e -> e.enemyType().equals(EnemyType.BRISEUR.name()))
                    .map(WaveSimulationService.EnemySnapshot::enemyId).findFirst();
            if (briseur.isPresent() && bilan.vague().ticks().stream()
                    .anyMatch(t -> t.reachedCastle().contains(briseur.get()))) passagesPalais++;
            var cibles = new java.util.HashMap<UUID, Integer>();
            int avantAlerte = 0;
            int pendant = 0;
            int total = 0;
            for (var tick : bilan.vague().ticks()) {
                int morts = tick.destroyedTowers().size();
                total += morts;
                if (debut == 0) continue;
                if (tick.tick() < debut) avantAlerte += morts;
                else if (tick.tick() <= fin) {
                    pendant += morts;
                    for (var coup : tick.towerDamageEvents()) {
                        if (coup.trace().type() == EnemyType.BRISEUR) {
                            frappesBriseur++;
                            if (coup.hpAfter() == 0) victimesBriseur++;
                            cibles.put(coup.towerId(), coup.hpAfter());
                        }
                        cibles.replace(coup.towerId(), coup.hpAfter());
                    }
                }
            }
            toursFragiles += (int) cibles.values().stream().filter(pv -> pv > 0 && pv <= 10).count();
            assertThat(total).isEqualTo(detruites);
            if (debut > 0) {
                combats++;
                toursAuSeuil += avant - avantAlerte;
                pertesAuSeuil += pendant;
                if (pendant > 0) combatsAvecPerte++;
            }
        }

        void afficher(String serie) {
            System.out.printf("Siège %s : v10 %d, pertes %d/%d, rasées %d, dragon %d, pertes %d/%d, combats touchés %d, coups %d, détruites par le Briseur %d, fragiles %d, passages palais %d%n",
                    serie, vagues, pertes, tours, sansDefense, combats, pertesAuSeuil, toursAuSeuil,
                    combatsAvecPerte, frappesBriseur, victimesBriseur, toursFragiles, passagesPalais);
        }
    }
}
