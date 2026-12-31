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
import com.kcdformes.domain.model.SeuilSolkar;
import com.kcdformes.domain.model.Wave;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.assertj.core.api.Assertions.within;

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
        assertThat(paliers).extracting(MembreSolkar::xpProchainGrade)
                .containsExactly(3, 3, 3, 6, 6, 6, 9, 9, 9, null);
        assertThat(paliers.getLast().grade()).isEqualTo(MembreSolkar.Grade.DIVIN);
        assertThat(paliers.getLast().etat().pv()).isEqualTo(17);
    }

    @Test
    @DisplayName("Chaque recrue et la garnison éliminent la première colonne sans tour")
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

    private MembreSolkar enLigne(String id, int xp, double position) {
        return new MembreSolkar(new Recrue(id, 50, position, xp, 0, true), CombatHeros.Ordre.TENIR);
    }

    private WaveSimulationService.ResultatEscouade combat(List<MembreSolkar> groupe, EnemyType type) {
        var carte = MapCatalog.buildMap("desert");
        var cible = new Enemy(type, carte.getPathStart().x(), carte.getPathStart().y(), 0, 900);
        return simulation.simulerEscouade(carte, new Wave(10, List.of(cible)), palais(), groupe, Difficulte.NORMAL);
    }

    // Une riposte par passage, sans maintenir artificiellement un troll au contact.
    private WaveSimulationService.ResultatEscouade passages(List<MembreSolkar> groupe, int nombre) {
        var carte = MapCatalog.buildMap("desert");
        var colonne = java.util.stream.IntStream.range(0, nombre)
                .mapToObj(i -> creerEnnemi(carte, EnemyType.TROLL, i * 10)).toList();
        return simulation.simulerEscouade(carte, new Wave(1, colonne), palais(), groupe, Difficulte.NORMAL);
    }

    private int premiereLame(List<MembreSolkar> groupe, EnemyType type) {
        return combat(groupe, type).heros().stream()
                .filter(t -> t.heros().equals("nayla") && t.impact() != null)
                .findFirst().orElseThrow().impact().degatsInfliges();
    }

    @Test
    @DisplayName("Nayla exploite une cible tenue par Zahir dès que les deux sont Rares")
    void ouverture() {
        var nayla = enLigne("nayla", 3, 0.65);
        assertThat(premiereLame(List.of(enLigne("zahir", 3, 0.65), nayla), EnemyType.TROLL)).isEqualTo(55);
        assertThat(premiereLame(List.of(enLigne("zahir", 2, 0.65), nayla), EnemyType.TROLL)).isEqualTo(42);
        assertThat(premiereLame(List.of(enLigne("zahir", 3, 2), nayla), EnemyType.TROLL)).isEqualTo(42);
    }

    @Test
    @DisplayName("Seul le supplément magique de la lame traverse l’armure et exige Idriss à proximité")
    void enchantement() {
        var nayla = enLigne("nayla", 6, 0.65);
        assertThat(premiereLame(List.of(nayla, enLigne("idriss", 3, 2.8)), EnemyType.DARK_KNIGHT)).isEqualTo(12);
        assertThat(premiereLame(List.of(nayla, enLigne("idriss", 6, 2.8)), EnemyType.DARK_KNIGHT)).isEqualTo(18);
        assertThat(premiereLame(List.of(nayla, enLigne("idriss", 6, 6)), EnemyType.DARK_KNIGHT)).isZero();
    }

    @Test
    @DisplayName("Le bouclier absorbe une première riposte puis peut céder")
    void bouclier() {
        var groupe = List.of(enLigne("zahir", 3, 0.65), enLigne("idriss", 3, 2.8));
        var couts = passages(groupe, 2).heros().stream()
                .filter(t -> t.heros().equals("zahir") && t.impact() != null)
                .map(t -> t.impact().degatsSubis()).toList();
        assertThat(couts).startsWith(0, 3);
    }

    @Test
    @DisplayName("Seul le trio divin réuni immobilise et frappe aussi les ennemis derrière la première ligne")
    void eclipseSolaire() {
        for (int xp : List.of(8, 9)) {
            var carte = MapCatalog.buildMap("desert");
            var ligne = List.of(enLigne("zahir", 9, 2.0), enLigne("nayla", xp, 2.0), enLigne("idriss", 9, 3.0));
            var tete = new Enemy(EnemyType.TROLL, 0, 0, 0, 5000);
            var arriere = new Enemy(EnemyType.TROLL, 0, 0, 9, 500);
            var vague = new Wave(10, List.of(tete, arriere));
            var resultat = simulation.simulerEscouade(carte, vague, palais(), ligne, Difficulte.NORMAL);
            var trace = resultat.vague().ticks().stream().flatMap(t -> t.enemies().stream())
                    .filter(e -> e.enemyId().equals(arriere.getId())).toList();
            assertThat(trace.get(10).hp()).isEqualTo(xp == 9 ? 284 : 500);
            if (xp == 9) {
                assertThat(trace.get(4)).isEqualTo(trace.get(3));
                assertThat(trace.get(7).hp()).isEqualTo(392);
            }
        }
    }

    @Test
    @DisplayName("Idriss tombe au séisme, les renforts repartent dès le tick suivant sans subir le soleil")
    void interruptionEclipse() {
        var carte = MapCatalog.buildMap("desert");
        var idriss = new MembreSolkar(new Recrue("idriss", 1, 1.55, 9, 0, true), CombatHeros.Ordre.TENIR);
        var ligne = List.of(enLigne("zahir", 9, 1.55), enLigne("nayla", 9, 1.55), idriss);
        var tete = new Enemy(EnemyType.TROLL, 0, 0, 0, 5000);
        var renfort = new Enemy(EnemyType.TROLL, 0, 0, 10, 500);
        var vague = new Wave(10, List.of(tete, renfort));
        var bilan = simulation.simulerEscouade(carte, vague, palais(), ligne, Difficulte.NORMAL);
        assertThat(bilan.heros()).filteredOn(t -> t.eclipse() != null && t.eclipse().phase() != null)
                .extracting(t -> t.eclipse().phase()).containsExactly(CombatHeros.Phase.SEISME);
        assertThat(bilan.heros()).filteredOn(t -> t.heros().equals("idriss") && t.pv() == 0)
                .first().extracting(CombatHeros.TickHeros::tick).isEqualTo(12);
        var trace = bilan.vague().ticks().stream().flatMap(t -> t.enemies().stream())
                .filter(e -> e.enemyId().equals(renfort.getId())).toList();
        assertThat(trace.get(2)).isNotEqualTo(trace.get(1));
        assertThat(trace.get(4).hp()).isEqualTo(500);
    }

    @Test
    @DisplayName("Éclipse unique par vague, aucun effet pour un trio séparé, aucun mort compté deux fois")
    void porteeEtJournalEclipse() {
        for (double lieu : List.of(2.8, 8.0)) {
            var carte = MapCatalog.buildMap("desert");
            var ligne = List.of(enLigne("zahir", 9, 2), enLigne("nayla", 9, 2), enLigne("idriss", 9, lieu));
            var tete = new Enemy(EnemyType.TROLL, 0, 0, 0, 5000);
            var faible = new Enemy(EnemyType.TROLL, 0, 0, 9, 100);
            var vague = new Wave(10, List.of(tete, faible));
            var bilan = simulation.simulerEscouade(carte, vague, palais(), ligne, Difficulte.NORMAL);
            var phases = bilan.heros().stream().filter(t -> t.eclipse() != null && t.eclipse().phase() != null)
                    .map(t -> t.eclipse().phase()).toList();
            if (lieu == 8.0) {
                assertThat(phases).isEmpty();
            } else {
                assertThat(phases).containsExactly(CombatHeros.Phase.SEISME, CombatHeros.Phase.SOLEIL, CombatHeros.Phase.LAMES);
                assertThat(bilan.vague().ticks().get(14).deaths()).containsExactly(faible.getId());
                assertThat(bilan.vague().goldEarned()).isEqualTo(EnemyType.TROLL.goldReward);
            }
            assertThat(bilan.vague().ticks().stream().flatMap(t -> t.deaths().stream())).doesNotHaveDuplicates();
        }
    }

    @Test
    @DisplayName("Chaque héros peut fermer seul et le rappel retire les ennemis présents sans or ni mort")
    void fermerSansTuer() {
        for (var profil : MembreSolkar.PROFILS) {
            var carte = MapCatalog.buildMap("desert");
            var heros = enLigne(profil.id(), 8, 1).commander(CombatHeros.Ordre.DEPLOYER);
            var ennemi = new Enemy(EnemyType.TROLL, 0, 3, 0, 5000);
            var vague = new Wave(10, List.of(ennemi, creerEnnemi(carte, EnemyType.ORC, 50)));
            var resultat = simulation.simulerEscouade(carte, vague, palais(), List.of(heros), Difficulte.FACILE,
                    new SeuilSolkar(3));
            assertThat(resultat.seuil().ferme()).isTrue();
            assertThat(resultat.dragon()).extracting(DragonSolaire.Evenement::phase)
                    .containsExactly(DragonSolaire.Phase.ALERTE, DragonSolaire.Phase.SOUFFLE, DragonSolaire.Phase.FERMETURE);
            assertThat(resultat.dragon()).allMatch(e -> e.seuil().position().equals(carte.getPathStart()));
            assertThat(resultat.vague().ticks()).hasSize(25);
            assertThat(resultat.vague().ticks().getLast().enemies()).isEmpty();
            assertThat(resultat.vague().ticks()).allMatch(t -> t.deaths().isEmpty() && t.reachedCastle().isEmpty());
            assertThat(resultat.vague().goldEarned()).isZero();
            assertThat(vague.getStatus()).isEqualTo(Wave.WaveStatus.VICTORY);
        }
    }

    @Test
    @DisplayName("Tenir seul ne touche pas aux bornes, mais couvre Nayla quand elle attaque")
    void couvrirAuSeuil() {
        var carte = MapCatalog.buildMap("desert");
        var garde = enLigne("zahir", 8, 1);
        var seule = simulation.simulerEscouade(carte, new Wave(7, List.of(creerEnnemi(carte, EnemyType.ORC, 30))),
                palais(), List.of(garde), Difficulte.FACILE);
        assertThat(seule.dragon()).isEmpty();
        var nayla = enLigne("nayla", 8, 1).commander(CombatHeros.Ordre.DEPLOYER);
        var duo = simulation.simulerEscouade(carte, new Wave(7, List.of(creerEnnemi(carte, EnemyType.ORC, 30))),
                palais(), List.of(nayla, garde), Difficulte.FACILE, new SeuilSolkar(1));
        assertThat(duo.dragon()).extracting(DragonSolaire.Evenement::heros).containsExactly("zahir", "zahir", "nayla");
        assertThat(duo.dragon().getLast().phase()).isEqualTo(DragonSolaire.Phase.RUPTURE);
        assertThat(duo.seuil().frappes()).isEqualTo(2);
    }

    @Test
    @DisplayName("Un assaillant tombé sous le souffle ne frappe pas et conserve son XP")
    void souffleFatal() {
        var carte = MapCatalog.buildMap("desert");
        var fragile = new MembreSolkar(new Recrue("zahir", 10, 1.0, 7, 0, true), CombatHeros.Ordre.DEPLOYER);
        var vague = new Wave(9, List.of(creerEnnemi(carte, EnemyType.GOBLIN, 30)));
        var bilan = simulation.simulerEscouade(carte, vague, palais(), List.of(fragile), Difficulte.NORMAL,
                new SeuilSolkar(3));
        assertThat(bilan.seuil().frappes()).isEqualTo(3);
        assertThat(bilan.membres().getFirst().etat()).isEqualTo(new Recrue("zahir", 0, null, 7, 3, true));
    }

    @Test
    @DisplayName("Après la frappe, le héros tient la borne et laisse les renforts à la défense du palais")
    void maintienBorne() {
        var carte = MapCatalog.buildMap("desert");
        var heros = enLigne("zahir", 8, 1).commander(CombatHeros.Ordre.DEPLOYER);
        var renfort = creerEnnemi(carte, EnemyType.DARK_KNIGHT, 32);
        var assaut = new Wave(9, List.of(renfort));
        var resultat = simulation.simulerEscouade(carte, assaut, palais(), List.of(heros), Difficulte.NORMAL,
                new SeuilSolkar(2));
        assertThat(resultat.seuil().frappes()).isEqualTo(3);
        assertThat(resultat.membres().getFirst().etat().pv()).isEqualTo(40);
        assertThat(resultat.heros()).allMatch(t -> t.impact() == null);
        assertThat(resultat.vague().castleDamageTaken()).isPositive();
    }

    @Test
    @DisplayName("Zahir reconstitue la moitié des PV perdus en ripostes uniquement au bilan")
    void cuirasseDeSable() {
        for (int pv : List.of(84, 5)) {
            var recrue = new Recrue("zahir", pv, 1.0, 0, 0, true);
            var zahir = new MembreSolkar(recrue, CombatHeros.Ordre.TENIR);
            var resultat = passages(List.of(zahir), 3);
            assertThat(resultat.heros().getLast().pv()).isEqualTo(pv == 84 ? 72 : 0);
            assertThat(resultat.membres().getFirst().etat().pv()).isEqualTo(pv == 84 ? 78 : 0);
        }
    }

    @Test
    @DisplayName("Le souffle vise le garde puis le Dragon annonce et frappe l’arrière avant l’ouverture")
    void tirSurArriere() {
        for (var difficulte : List.of(Difficulte.FACILE, Difficulte.NORMAL)) {
            var carte = MapCatalog.buildMap("desert");
            var garde = enLigne("zahir", 8, 1);
            var mage = enLigne("idriss", 8, 2.8).commander(CombatHeros.Ordre.DEPLOYER);
            var vague = new Wave(9, List.of(creerEnnemi(carte, EnemyType.GOBLIN, 40)));
            var resultat = simulation.simulerEscouade(carte, vague, palais(), List.of(garde, mage),
                    difficulte, new SeuilSolkar(3));
            assertThat(resultat.dragon()).extracting(DragonSolaire.Evenement::tick).containsExactly(1, 13, 14, 24, 25);
            assertThat(resultat.dragon()).extracting(DragonSolaire.Evenement::heros)
                    .containsExactly("zahir", "zahir", "idriss", "idriss", "idriss");
            assertThat(resultat.membres().getFirst().etat().pv()).isEqualTo(difficulte == Difficulte.FACILE ? 45 : 40);
            assertThat(resultat.membres().getLast().etat().pv()).isEqualTo(difficulte == Difficulte.FACILE ? 43 : 36);
        }
    }

    @Test
    @DisplayName("La cuirasse plafonne la récupération même après douze ripostes")
    void plafondCuirasse() {
        var resultat = passages(List.of(enLigne("zahir", 0, 1)), 12);
        assertThat(resultat.heros().getLast().pv()).isEqualTo(2);
        assertThat(resultat.membres().getFirst().etat().pv()).isEqualTo(10);
    }

    @Test
    @DisplayName("Le trait vise la position, même si Nayla est en retrait et Idriss hors de portée")
    void traitSurNayla() {
        var carte = MapCatalog.buildMap("desert");
        var groupe = List.of(enLigne("zahir", 8, 1).commander(CombatHeros.Ordre.DEPLOYER),
                enLigne("nayla", 8, 6), enLigne("idriss", 8, 7));
        var vague = new Wave(9, List.of(creerEnnemi(carte, EnemyType.GOBLIN, 40)));
        var bilan = simulation.simulerEscouade(carte, vague, palais(), groupe, Difficulte.NORMAL, new SeuilSolkar(3));
        assertThat(bilan.dragon()).extracting(DragonSolaire.Evenement::heros)
                .containsExactly("zahir", "zahir", "nayla", "nayla", "zahir");
        assertThat(bilan.membres().get(1).etat().pv()).isEqualTo(36);
        assertThat(bilan.membres().get(2).etat().pv()).isEqualTo(50);
    }

    @Test
    @DisplayName("Idriss isolé peut tomber après le souffle et avant sa frappe sur la dernière borne")
    void traitFatal() {
        var carte = MapCatalog.buildMap("desert");
        var mage = new MembreSolkar(new Recrue("idriss", 24, 2.8, 8, 0, true), CombatHeros.Ordre.DEPLOYER);
        var vague = new Wave(9, List.of(creerEnnemi(carte, EnemyType.GOBLIN, 40)));
        var bilan = simulation.simulerEscouade(carte, vague, palais(), List.of(mage), Difficulte.NORMAL, new SeuilSolkar(3));
        assertThat(bilan.seuil().frappes()).isEqualTo(3);
        assertThat(bilan.membres().getFirst().etat()).isEqualTo(new Recrue("idriss", 0, null, 8, 3, true));
    }

    @Test
    @DisplayName("Zahir et le troll se croisent en frappant, sans perdre un pas")
    void croisement() {
        var carte = MapCatalog.buildMap("desert");
        var troll = new Enemy(EnemyType.TROLL, 0, 3, 0, 3000);
        var marche = enLigne("zahir", 0, 14).commander(CombatHeros.Ordre.DEPLOYER);
        var r = simulation.simulerEscouade(carte, new Wave(4, List.of(troll)), palais(),
                List.of(marche), Difficulte.NORMAL);
        assertThat(r.heros().get(59).x()).isCloseTo(4.0, within(0.001));
        assertThat(r.heros()).anyMatch(t -> t.impact() != null && t.impact().degatsInfliges() > 0);
        assertThat(r.vague().ticks().get(69).enemies().getFirst().x()).isCloseTo(7.0, within(0.001));
    }

    @Test
    @DisplayName("Un duel arrête un seul héros, expire une fois et laisse passer les renforts")
    void duelLimite() {
        for (var type : List.of(EnemyType.DARK_KNIGHT, EnemyType.BRISEUR)) {
            var carte = MapCatalog.buildMap("desert");
            var chef = new Enemy(type, 0, 3, 0, 5000);
            var renfort = new Enemy(EnemyType.GOBLIN, 0, 3, 1, 5000);
            var groupe = List.of(enLigne("zahir", 9, 15), enLigne("nayla", 9, 15)).stream()
                    .map(m -> m.commander(CombatHeros.Ordre.DEPLOYER)).toList();
            var r = simulation.simulerEscouade(carte, new Wave(10, List.of(chef, renfort)), palais(),
                    groupe, Difficulte.NORMAL);
            var positions = r.vague().ticks().stream().flatMap(t -> t.enemies().stream())
                    .filter(e -> e.enemyId().equals(chef.getId())).map(e -> e.x()).limit(76).toList();
            int duree = type == EnemyType.DARK_KNIGHT ? 25 : 41;
            assertThat(positions.size() - positions.stream().distinct().count()).isEqualTo(duree);
            assertThat(r.heros()).filteredOn(t -> t.duel() == type).hasSize(duree)
                    .extracting(t -> t.heros()).containsOnly("nayla");
            assertThat(r.heros().stream().filter(t -> t.tick() == 57 && t.x() > 5.01)).hasSize(1);
            assertThat(r.vague().ticks().get(56).enemies()).anyMatch(e ->
                    e.enemyId().equals(renfort.getId()) && e.x() > 15);
        }
    }

    @Test
    @DisplayName("Une élimination au passage rapporte une seule fois la prime du gobelin")
    void primeHeros() {
        var carte = MapCatalog.buildMap("desert");
        var vague = new Wave(1, List.of(creerEnnemi(carte, EnemyType.GOBLIN, 0)));
        var r = simulation.simulerEscouade(carte, vague, palais(),
                List.of(enLigne("zahir", 0, 4), enLigne("nayla", 0, 4)), Difficulte.NORMAL);
        assertThat(r.vague().goldEarned()).isEqualTo(EnemyType.GOBLIN.goldReward);
        assertThat(r.vague().ticks()).flatExtracting(t -> t.deaths()).hasSize(1);
    }

    @Test
    @DisplayName("Zahir vainc son adversaire en duel et reprend sa marche au tick suivant")
    void duelInterrompu() {
        var carte = MapCatalog.buildMap("desert");
        var briseur = new Enemy(EnemyType.BRISEUR, 0, 3, 0, 1);
        var renfort = creerEnnemi(carte, EnemyType.TROLL, 50);
        var zahir = enLigne("zahir", 0, 12).commander(CombatHeros.Ordre.DEPLOYER);
        var r = simulation.simulerEscouade(carte, new Wave(7, List.of(briseur, renfort)),
                palais(), List.of(zahir), Difficulte.NORMAL);
        var mort = r.heros().stream().filter(t -> t.impact() != null && t.impact().ennemiElimine())
                .findFirst().orElseThrow();
        assertThat(mort.impact().ennemi()).isEqualTo(briseur.getId());
        assertThat(mort.duel()).isEqualTo(EnemyType.BRISEUR);
        var suite = r.heros().get(mort.tick());
        assertThat(suite.duel()).isNull();
        assertThat(suite.x()).isLessThan(mort.x());
    }
}
