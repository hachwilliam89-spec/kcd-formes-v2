package com.kcdformes.domain.service;

import com.kcdformes.domain.model.*;
import com.kcdformes.domain.service.CombatHeros.Ordre;
import com.kcdformes.domain.service.CombatHeros.TickHeros;
import com.kcdformes.domain.service.DialoguesSolkar.Intervention;
import com.kcdformes.domain.service.WaveSimulationService.*;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.HashSet;

import static com.kcdformes.domain.model.ProfilHeros.*;
import static org.assertj.core.api.Assertions.assertThat;

class DialoguesSolkarTest {
    private final GameMap carte = MapCatalog.buildMap("desert");

    private Game partie(ProfilHeros profil, int vague, int absence) {
        return partie(profil, vague, absence, absence == 0 ? 1 : 0);
    }

    private Game partie(ProfilHeros profil, int vague, int absence, int pv) {
        UUID joueur = UUID.randomUUID();
        var recrue = new Recrue(profil.id(), pv, null, 2, absence, true);
        return new Game(UUID.randomUUID(), joueur, new Castle(joueur, "Solkar"), "desert", 6,
                Game.ModePartie.HISTOIRE, new Game.Progress(GameStatus.IN_PROGRESS, vague - 1, 250, 0, false, null),
                Difficulte.NORMAL, recrue, Set.of(), List.of(), List.of());
    }

    private List<Intervention> jouer(Game partie, Ordre ordre, int pv) {
        var profil = partie.profilRecrue();
        var ennemis = List.of(new EnemySnapshot(UUID.randomUUID(), "SAPEUR", 0, 3, 10, 10),
                new EnemySnapshot(UUID.randomUUID(), "DARK_KNIGHT", 0, 3, 10, 10));
        var tick = new TickSnapshot(1, ennemis, List.of(), List.of(), List.of(), List.of(),
                List.of(UUID.randomUUID()), List.of(), List.of(), List.of(), 20, null);
        var simulation = new SimulationResult(List.of(tick), 0, 80);
        List<TickHeros> heros = ordre == Ordre.DEPLOYER
                ? List.of(new TickHeros(1, profil.id(), 16, 3, pv, profil.pvMax(), false, null, 0, 0, 0, null, null)) : List.of();
        var apres = ordre == Ordre.DEPLOYER ? partie.getRecrue().apresSortie(pv, 16, true, Difficulte.NORMAL)
                : partie.getRecrue().auPalais(profil);
        return new DialoguesSolkar(partie).composer(carte, profil, ordre,
                new ResultatVagueCampagne(simulation, heros, apres));
    }

    @Test
    @DisplayName("Idriss à terre au tick du chevalier parle depuis l’infirmerie au bilan")
    void chuteIdriss() {
        var jeu = partie(IDRISS, 3, 0);
        assertThat(jouer(jeu, Ordre.DEPLOYER, 0)).extracting(Intervention::id)
                .doesNotContain("chevalier").containsSubsequence("chute_idriss", "infirmerie_idriss", "bilan_3");
        assertThat(jeu.getRepliques()).doesNotContain("chevalier");
    }

    @Test
    @DisplayName("Zahir blessé conserve ses alertes et commande depuis sa civière")
    void zahirBlesse() {
        var jeu = partie(ZAHIR, 5, 3);
        assertThat(jouer(jeu, Ordre.RESTER_AU_PALAIS, 0)).extracting(Intervention::id)
                .doesNotContain("sapeur", "tour_perdue").containsSubsequence("civiere_zahir", "bilan_5");
        assertThat(jeu.getRepliques()).doesNotContain("sapeur", "tour_perdue");
    }

    @Test
    @DisplayName("Nayla franchit le virage en vie, une seule fois")
    void virage() {
        var jeu = partie(NAYLA, 2, 0);
        assertThat(jouer(jeu, Ordre.DEPLOYER, 1)).contains(new Intervention("virage", 1));
        assertThat(jouer(jeu, Ordre.DEPLOYER, 1)).extracting(Intervention::id).doesNotContain("virage");
    }

    @Test
    @DisplayName("La défaite remplace le bilan du prisonnier")
    void defaite() {
        var jeu = partie(ZAHIR, 5, 0);
        jeu.getCastle().takeDamage(Castle.MAX_HP);
        assertThat(jouer(jeu, Ordre.DEPLOYER, 0)).filteredOn(i -> i.tick() == null)
                .containsExactly(new Intervention("defaite", null));
    }

    @Test
    @DisplayName("Chaque intervention produite à Solkar possède un texte dans le catalogue Godot")
    void catalogueGodot() throws IOException {
        var catalogue = Files.readString(Path.of("../client-godot/ui/campagne/RepliquesSolkar.gd"));
        var identifiants = new HashSet<String>();
        for (var profil : List.of(ZAHIR, NAYLA, IDRISS)) {
            for (int vague = 1; vague <= 10; vague++) {
                for (int absence : List.of(0, 1, 2)) {
                    var jeu = partie(profil, vague, absence);
                    jouer(jeu, Ordre.RESTER_AU_PALAIS, 0).forEach(i -> identifiants.add(i.id()));
                }
                for (int pv : List.of(0, 1)) {
                    var jeu = partie(profil, vague, 0);
                    jouer(jeu, Ordre.DEPLOYER, pv).forEach(i -> identifiants.add(i.id()));
                }
                var jeu = partie(profil, vague, 0, profil.pvMax());
                jouer(jeu, Ordre.DEPLOYER, 1).forEach(i -> identifiants.add(i.id()));
            }
        }
        var perdu = partie(ZAHIR, 2, 0);
        perdu.getCastle().takeDamage(Castle.MAX_HP);
        jouer(perdu, Ordre.RESTER_AU_PALAIS, 0).forEach(i -> identifiants.add(i.id()));
        assertThat(identifiants).contains("sortie_idriss", "bilan_5_garde", "bilan_10", "defaite");
        identifiants.addAll(List.of("dragon", "borne", "fermeture", "seuil_ouvert", "briseur",
                "tour_briseur", "sommation", "rappel_briseur", "briseur_vaincu", "fermeture_briseur"));
        for (String id : identifiants) {
            assertThat(catalogue).as(id).contains("\"" + id + "\": [");
        }
    }
}
