package com.kcdformes.domain.service;

import com.kcdformes.domain.model.Castle;
import com.kcdformes.domain.model.Difficulte;
import com.kcdformes.domain.model.Enemy;
import com.kcdformes.domain.model.EnemyType;
import com.kcdformes.domain.model.GameMap;
import com.kcdformes.domain.model.MapCatalog;
import com.kcdformes.domain.model.MembreSolkar;
import com.kcdformes.domain.model.Position;
import com.kcdformes.domain.model.ProfilHeros;
import com.kcdformes.domain.model.Recrue;
import com.kcdformes.domain.model.Wave;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class CombatHerosTest {
    private final WaveSimulationService simulation = new WaveSimulationService(new PathfindingService());

    @Test
    @DisplayName("Zahir quitte le palais, s’arrête au contact et blesse l’ennemi au tick d’impact")
    void zahirAvancePuisFrappeAuMomentDeLImpact() {
        GameMap carte = MapCatalog.buildMap("desert");
        Enemy ennemi = creerEnnemi(carte, EnemyType.GOBLIN, 0);
        var resultat = simulation.simulerCampagne(carte, new Wave(1, List.of(ennemi)), palais(),
                ProfilHeros.ZAHIR, CombatHeros.Ordre.DEPLOYER);

        assertThat(resultat.heros().getFirst().x()).isLessThan(carte.getPathEnd().x());
        var preparation = resultat.heros().stream().filter(CombatHeros.TickHeros::debutAttaque).findFirst().orElseThrow();
        var impact = resultat.heros().stream().filter(tick -> tick.impact() != null).findFirst().orElseThrow();
        assertThat(impact.tick()).isEqualTo(preparation.tick() + ProfilHeros.ZAHIR.preparationTicks());
        assertThat(impact.x()).isEqualTo(preparation.x());
        assertThat(impact.y()).isEqualTo(preparation.y());
        assertThat(impact.impact().ennemi()).isEqualTo(ennemi.getId());
        assertThat(impact.impact().degatsSubis()).isEqualTo(7);
        assertThat(impact.impact().riposteEsquivee()).isFalse();
        int pvAvant = resultat.vague().ticks().get(impact.tick() - 2).enemies().getFirst().hp();
        int pvApres = resultat.vague().ticks().get(impact.tick() - 1).enemies().getFirst().hp();
        assertThat(pvAvant - pvApres).isEqualTo(impact.impact().degatsInfliges());
    }

    @Test
    @DisplayName("Le héros reste au palais si le joueur ne le déploie pas")
    void resterAuPalaisNeChangePasLeCombat() {
        GameMap carte = MapCatalog.buildMap("desert");
        Enemy ennemi = creerEnnemi(carte, EnemyType.GOBLIN, 0);
        var attente = simulation.simulerCampagne(carte, new Wave(1, List.of(ennemi)), palais(),
                ProfilHeros.ZAHIR, CombatHeros.Ordre.RESTER_AU_PALAIS);

        var survie = simulation.simulate(carte, new Wave(1, List.of(creerEnnemi(carte, EnemyType.GOBLIN, 0))), palais());
        assertThat(attente.heros()).isEmpty();
        assertThat(attente.vague().castleDamageTaken()).isEqualTo(survie.castleDamageTaken());
        assertThat(attente.vague().ticks()).hasSameSizeAs(survie.ticks());
    }

    @Test
    @DisplayName("À zéro PV, le héros cesse d’arrêter les assaillants")
    void herosIncapaciteLibereLaRoute() {
        GameMap carte = MapCatalog.buildMap("desert");
        Enemy ennemi = creerEnnemi(carte, EnemyType.ORC, 0);
        var recrue = new ProfilHeros("recrue", 1, 0.18, 1, 3, 5);
        var resultat = simulation.simulerCampagne(carte, new Wave(1, List.of(ennemi)), palais(),
                recrue, CombatHeros.Ordre.DEPLOYER);
        var defaite = resultat.heros().stream().filter(tick -> tick.pv() == 0).findFirst().orElseThrow();

        assertThat(defaite.impact().degatsSubis()).isEqualTo(1);
        assertThat(resultat.heros()).last().satisfies(tick -> {
            assertThat(tick.pv()).isZero();
            assertThat(tick.x()).isEqualTo(defaite.x());
            assertThat(tick.y()).isEqualTo(defaite.y());
            assertThat(tick.impact()).isNull();
        });
        assertThat(resultat.vague().ticks().getLast().tick()).isGreaterThan(defaite.tick());
        assertThat(resultat.vague().ticks().stream().flatMap(tick -> tick.reachedCastle().stream()))
                .contains(ennemi.getId());
    }

    @Test
    @DisplayName("La sortie du héros attend un ennemi apparu avant de lancer une attaque")
    void ennemiRetardeNeDeclenchePasUneAttaqueInvisible() {
        GameMap carte = MapCatalog.buildMap("desert");
        int tempsAttente = 500;
        var resultat = simulation.simulerCampagne(carte,
                new Wave(1, List.of(creerEnnemi(carte, EnemyType.GOBLIN, tempsAttente))), palais(),
                ProfilHeros.ZAHIR, CombatHeros.Ordre.DEPLOYER);

        assertThat(resultat.heros().subList(0, tempsAttente))
                .noneMatch(tick -> tick.debutAttaque() || tick.impact() != null);
        assertThat(resultat.heros().subList(tempsAttente, resultat.heros().size()))
                .anyMatch(tick -> tick.impact() != null);
    }

    @Test
    @DisplayName("Le premier prototype refuse le déploiement sur une carte à plusieurs voies")
    void premierPrototypeNeChoisitPasUneVoieImplicitement() {
        GameMap carte = MapCatalog.buildMap("spring");
        assertThatThrownBy(() -> simulation.simulerCampagne(carte, new Wave(1, List.of()), palais(),
                ProfilHeros.ZAHIR, CombatHeros.Ordre.DEPLOYER))
                .isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    @DisplayName("Le coup fatal partage le même tick que la mort et ne provoque aucune riposte")
    void coupFatalAlimenteLaLectureDeVague() {
        GameMap carte = MapCatalog.buildMap("desert");
        Enemy ennemi = creerEnnemi(carte, EnemyType.GOBLIN, 0);
        var garde = new ProfilHeros("garde", 30, 0.18, 60, 2, 4);
        var resultat = simulation.simulerCampagne(carte, new Wave(1, List.of(ennemi)), palais(),
                garde, CombatHeros.Ordre.DEPLOYER);

        assertThat(resultat.heros()).last().satisfies(tick -> {
            assertThat(tick.heros()).isEqualTo("garde");
            assertThat(tick.impact().degatsInfliges()).isEqualTo(ennemi.getMaxHp());
            assertThat(tick.impact().degatsSubis()).isZero();
            assertThat(tick.pv()).isEqualTo(garde.pvMax());
            assertThat(resultat.vague().ticks().get(tick.tick() - 1).deaths()).containsExactly(ennemi.getId());
        });
    }

    @Test
    @DisplayName("Nayla frappe deux fois par attaque et esquive la première riposte puis une sur deux")
    void naylaEnchaineLesLamesEtAlterneLesEsquives() {
        GameMap carte = MapCatalog.buildMap("desert");
        Enemy orc = creerEnnemi(carte, EnemyType.ORC, 0);
        var ticks = simulation.simulerCampagne(carte, new Wave(1, List.of(orc)), palais(),
                ProfilHeros.NAYLA, CombatHeros.Ordre.DEPLOYER).heros();

        assertThat(ticks.getFirst().pv()).isEqualTo(56);
        var attaques = ticks.stream().filter(CombatHeros.TickHeros::debutAttaque).toList();
        int debut = attaques.getFirst().tick();
        assertThat(attaques).extracting(CombatHeros.TickHeros::tick).startsWith(debut, debut + 7);
        var impacts = ticks.stream().filter(tick -> tick.impact() != null).toList();
        assertThat(impacts).extracting(CombatHeros.TickHeros::tick)
                .startsWith(debut + 2, debut + 4, debut + 9, debut + 11);
        assertThat(impacts).extracting(tick -> tick.impact().degatsInfliges())
                .containsExactly(12, 12, 12, 12, 12, 12, 12, 12, 4);
        assertThat(impacts).extracting(tick -> tick.impact().degatsSubis())
                .containsExactly(0, 0, 0, 7, 0, 0, 0, 7, 0);
        assertThat(impacts).filteredOn(tick -> tick.impact().riposteEsquivee())
                .extracting(CombatHeros.TickHeros::tick).containsExactly(debut + 4, debut + 18);
        assertThat(impacts.getLast().pv()).isEqualTo(42);
    }

    @Test
    @DisplayName("Une première lame fatale annule la seconde sans transférer le coup ni consommer l’esquive")
    void naylaPrepareUneNouvelleAttaqueApresUneElimination() {
        GameMap carte = MapCatalog.buildMap("desert");
        Enemy blesse = creerEnnemi(carte, EnemyType.GOBLIN, 0);
        blesse.takeDamage(blesse.getMaxHp() - 10);
        Enemy suivant = creerEnnemi(carte, EnemyType.GOBLIN, 0);
        var resultat = simulation.simulerCampagne(carte, new Wave(1, List.of(blesse, suivant)), palais(),
                ProfilHeros.NAYLA, CombatHeros.Ordre.DEPLOYER);
        var impacts = resultat.heros().stream().filter(tick -> tick.impact() != null).toList();
        int mort = impacts.getFirst().tick();
        assertThat(resultat.vague().ticks().get(mort - 1).deaths()).containsExactly(blesse.getId());
        assertThat(impacts.get(1).tick()).isEqualTo(mort + 5);
        assertThat(impacts.get(1).impact().ennemi()).isEqualTo(suivant.getId());
        assertThat(impacts.getLast().pv()).isEqualTo(56);
    }

    private Enemy creerEnnemi(GameMap carte, EnemyType type, int attente) {
        Position origine = carte.getLanes().getFirst().getFirst();
        return new Enemy(type, origine.x(), origine.y(), attente);
    }

    private Castle palais() {
        return new Castle(UUID.randomUUID(), "Solkar");
    }

    @Test
    @DisplayName("La sortie suivante reprend les PV et la position sur la voie, sans repartir du palais")
    void poursuivreSortie() {
        var carte = MapCatalog.buildMap("desert");
        var profil = ProfilHeros.ZAHIR;
        var depart = new Recrue(profil.id(), 49, 8.0, 2, 0, true);
        var vague = new Wave(2, List.of(creerEnnemi(carte, EnemyType.GOBLIN, 0)));
        var bilan = simulation.simulerCampagne(carte, vague, palais(), profil, CombatHeros.Ordre.DEPLOYER,
                depart, Difficulte.NORMAL);

        var premier = bilan.heros().getFirst();
        assertThat(premier.pv()).isEqualTo(49);
        assertThat(premier.x()).isEqualTo(8.0 - profil.vitesse());
        assertThat(premier.y()).isEqualTo(3.0);
        assertThat(bilan.recrue().pv()).isEqualTo(bilan.heros().getLast().pv());
        assertThat(bilan.recrue().xp()).isEqualTo(3);
        assertThat(bilan.recrue().progression()).isLessThan(depart.progression());
    }

    @Test
    @DisplayName("Seule la magie d’Idriss traverse l’armure du Chevalier noir parmi les trois recrues")
    void armureEnchantee() {
        for (var profil : List.of(ProfilHeros.ZAHIR, ProfilHeros.NAYLA, ProfilHeros.IDRISS)) {
            var carte = MapCatalog.buildMap("desert");
            var chevalier = creerEnnemi(carte, EnemyType.DARK_KNIGHT, 0);
            var vague = new Wave(6, List.of(chevalier));
            var bilan = simulation.simulerCampagne(carte, vague, palais(), profil, CombatHeros.Ordre.DEPLOYER);
            var impacts = bilan.heros().stream().filter(t -> t.impact() != null).toList();
            assertThat(impacts).as(profil.id()).isNotEmpty();
            if (profil == ProfilHeros.IDRISS) {
                assertThat(impacts.getFirst().impact().degatsInfliges()).isEqualTo(profil.degats());
                assertThat(chevalier.isDead()).isTrue();
            } else {
                assertThat(impacts).allMatch(t -> t.impact().degatsInfliges() == 0);
            }
        }
    }

    @Test
    @DisplayName("Zahir tombe seul, Nayla passe Rare et Idriss garde son XP au palais")
    void blessuresEtGradesIndividuels() {
        var carte = MapCatalog.buildMap("desert");
        var equipe = List.of(
                new MembreSolkar(new Recrue("zahir", 1, 4.0, 2, 0, true), CombatHeros.Ordre.TENIR),
                new MembreSolkar(new Recrue("nayla", 56, null, 2, 0, true), CombatHeros.Ordre.DEPLOYER),
                new MembreSolkar(new Recrue("idriss", 43, 9.0, 6, 0, true), CombatHeros.Ordre.RESTER_AU_PALAIS));
        var vague = new Wave(4, List.of(creerEnnemi(carte, EnemyType.TROLL, 0)));
        var bilan = simulation.simulerEscouade(carte, vague, palais(), equipe, Difficulte.NORMAL).membres();
        var zahir = bilan.getFirst();
        assertThat(zahir.etat()).isEqualTo(new Recrue("zahir", 0, null, 2, 3, true));
        assertThatThrownBy(() -> zahir.commander(CombatHeros.Ordre.DEPLOYER))
                .isInstanceOf(IllegalArgumentException.class);
        assertThat(bilan.get(1).grade()).isEqualTo(MembreSolkar.Grade.RARE);
        assertThat(bilan.get(1).etat().xp()).isEqualTo(3);
        assertThat(bilan.get(2).etat()).isEqualTo(new Recrue("idriss", 43, null, 6, 0, true));
        assertThat(bilan.get(2).grade()).isEqualTo(MembreSolkar.Grade.LEGENDAIRE);
    }

    @Test
    @DisplayName("Chaque palier augmente les dégâts et réduit le coût d’une riposte sans soigner")
    void quatrePaliers() {
        var paliers = java.util.stream.IntStream.rangeClosed(0, 9)
                .mapToObj(xp -> new MembreSolkar(new Recrue("zahir", 17, 7.0, xp, 0, true), CombatHeros.Ordre.TENIR))
                .toList();
        assertThat(paliers).extracting(MembreSolkar::degats).containsExactly(72, 72, 72, 84, 84, 84, 96, 96, 96, 108);
        assertThat(paliers).extracting(MembreSolkar::riposte).containsExactly(4, 4, 4, 3, 3, 3, 2, 2, 2, 1);
        assertThat(paliers.getLast().grade()).isEqualTo(MembreSolkar.Grade.DIVIN);
        assertThat(paliers.getLast().etat().pv()).isEqualTo(17);
    }

    @Test
    @DisplayName("Chaque recrue peut arrêter seule une colonne de gobelins et d’orcs sans tour")
    void debutDeMissionSansTours() {
        for (var profil : MembreSolkar.PROFILS) {
            var carte = MapCatalog.buildMap("desert");
            var colonne = java.util.stream.IntStream.range(0, 12)
                    .mapToObj(i -> creerEnnemi(carte, i % 3 == 0 ? EnemyType.ORC : EnemyType.GOBLIN, 5 * i))
                    .toList();
            var combattant = new MembreSolkar(Recrue.nouvelle(profil), CombatHeros.Ordre.DEPLOYER);
            var resultat = simulation.simulerEscouade(carte, new Wave(1, colonne), palais(),
                    List.of(combattant), Difficulte.NORMAL);
            assertThat(resultat.vague().castleDamageTaken()).as(profil.id()).isZero();
            assertThat(resultat.membres().getFirst().etat().pv()).as(profil.id()).isPositive();
            assertThat(colonne).allMatch(Enemy::isDead);
        }
    }
}
