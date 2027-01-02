# Client de jeu Godot — architecture et règles

> Décision : [ADR 0001](adr/0001-client-de-jeu-godot.md). Document vivant : à mettre à jour dans le même commit que tout changement qui le rendrait faux.

## 1. Rôle et périmètre

- La V3 (`client-godot/`) sert le solo, la coopération et le versus sur ordinateur dans le navigateur, sous `/jouer/`. La V2 (Phaser) reste active sur téléphone, tablette et navigateur sans WebGL 2. Voir l’[ADR 0004](adr/0004-godot-ordinateur-phaser-telephone.md).
- Sur ordinateur compatible, `/?version=phaser` mémorise le choix classique et `/?version=godot` l’efface quand Godot est activé. Le choix du client ne change ni les règles ni la simulation.
- Il **affiche** l'état fourni par le serveur et **envoie des intentions** (poser / améliorer une tour, lancer une vague, choisir un bonus…). Il ne calcule **aucune** règle de jeu.
- Next.js garde : accueil, SEO / Open Graph, classement, compte. Il ne contient plus de code de jeu une fois la bascule faite.

## 2. Structure

```
client-godot/
  project.godot           filtre de texture par défaut : Nearest ; variables non typées = erreur
  autoload/               (ordre de chargement = ordre dans project.godot)
    Config.gd             URL du backend (réglage war_seasons/network/api_base_url + surcharges par plateforme)
    Session.gd            token + joueur, stockés dans user:// (chiffré)
    Api.gd                HTTPRequest + JWT → ApiResult ; 401 = session vidée + signal `unauthorized`
    Router.gd             navigation entre écrans (seul endroit qui change de scène)
    Sound.gd              bruitages et musique (mêmes fichiers et même mixage que frontend-web/lib/audio.ts), réglages gardés dans user://audio.cfg
  net/
    ApiResult.gd          résultat d'un appel : ok / status (0 = réseau) / data / error (message du backend)
    StompClient.gd        WebSocketPeer + trames STOMP 1.2 (CONNECT avec le JWT, abonnements renvoyés à chaque reconnexion)
    dto/                  classes typées des DTO, miroir des records Java (AuthResponseDto…)
  game/
    Game.tscn / Game.gd   écran de jeu (contrôleur) : carte, création de partie, pose au tap, vagues, bonus, recommencer
    hud/BilanSolo.tscn    renforts et défaite en survie, au-dessus du plateau
    hud/Hud.gd            socle des bandeaux solo et multijoueur : or, PV du château (en direct), vague, jauge, portraits d'ennemis
    hud/ZonesBataille.gd  emplacements des panneaux en pixels CSS, communs au solo, à la coop et au versus
    hud/solo/             HUD de la survie solo : GrilleSolo place les panneaux, MesuresSolo calcule les tailles du web, ThemeSolo en tire le thème, puis un script par panneau
    hud/LeaderboardPanel.gd cadre du classement en jeu ; le contenu vient de ui/home/TableauClassement.gd
    Grid.gd               seule conversion case ↔ espace local (CELL_SIZE = 40 ; ennemis : entier = centre de case)
    TickPlayer.gd         rejoue les ticks à 120 ms, interpole les ennemis, signaux tick_played / finished ; mode direct (play_live / push) pour le multijoueur
    TowerBar.gd           barre de construction depuis le catalogue serveur, partagée solo / coop / versus
    multi/Match.tscn      scène commune des écrans multijoueur (Coop.tscn et Versus.tscn en héritent)
    multi/MatchScreen.gd  socle : lobby (créer, rejoindre par code, prêt, démarrer), plateau live, pose, bonus, chat, écran de fin, reconnexion, chien de garde, reprise
    multi/GrilleMulti.gd  place les panneaux du salon et du combat ; MesuresMulti et ThemeMulti prolongent ceux du solo, avec les petits formats
    multi/BandeauMulti.gd, PiedMulti.gd, PanneauAdversaire.gd  bandeau, face-à-face ou équipe ou gardien, puis château adverse
    multi/CarteDuche.gd, VueDuche.gd, PlacesSalon.gd, Invitation.gd  salon : duché à choisir, places des joueurs, code à donner
    multi/BilanMulti.gd   fin de partie des deux modes : résultat, vague et tableau de score du duel
    multi/BonusMulti.gd   bandeau des choix reçus, reliques communes avec le bilan solo
    multi/Coop.gd         coop : plateau et château partagés (comportement par défaut du socle)
    multi/Versus.gd       versus : son plateau, envois chez l'adversaire, aperçu de sa grille, victoire / défaite
    multi/SendBar.gd      barre d'envoi depuis `GET /api/v1/versus/sends` (coût, revenu)
    multi/MiniBoard.gd    aperçu de la grille adverse (route, château selon ses PV, tours, ennemis), comme `MiniBoard.tsx`
    multi/SnapshotFeed.gd snapshots live → ticks rejouables par TickPlayer / BattleView (même rendu qu'en solo) ; détecte les trous du flux
    multi/ChatBox.gd      discussion de la partie, en bulles ; le texte des joueurs est un simple libellé, jamais du BBCode
    map/MapView.gd        sol exporté ou cases colorées, conversion du pointeur via Grid, survol et clic
    battle/ApercuPose.gd  silhouette, indication de pose, sélection et portées en solo, coop et versus
    battle/BattleView.gd  vue du combat, reproduction de GameScene.ts : décor, tours, ennemis, tirs, impacts, triés par profondeur
    battle/EffetsTir.gd   trajectoires, rayons, impacts et échafaudage des améliorations
    battle/AmbianceSaison.gd  grains de saison, halo du soleil et ondes de chaleur, créés par BattleView
    battle/EffetsSiege.gd  ondes, impacts et aiguillage des coups vers FrappesTroupes et FrappesGardiens (PinceauSiege)
    battle/GesteEnnemi.gd  geste en cours (marche, attaque) et image à montrer, communs à la vue 2D et au rendu pixel art en 2.5D
    battle/AllureEnnemi.gd orientation, appui et foulée d’un ennemi affiché
    battle/LevitationChevalier.gd  ombre, anneau et particules du Chevalier noir, et sa hauteur de vol
    battle/CalquePlateau.gd  calque coupé au bord du plateau, sous le cadre doré (pas de z_index) : météo au-dessus des unités, brume au sol
    battle/MarqueBrume.gd pictogramme des tours dont la brume réduit la portée
    battle/MouvementReduit.gd préférence système « réduire les animations »
    battle/DecorSet.gd    sol + décor exportés du web (assets/baked/<carte>/)
    battle/SeasonView.gd  terrain saisonnier, reproduction de GameScene.renderTerrainState : crue, berges annoncées, pluie, flaques, grêle (printemps) ; boue, averse, brume (automne) ; tours suspendues estompées
    entities/             scènes Tower, Enemy, Projectile, Castle avec sprites — à venir
  visuals/
    MapPalette.gd + map_palette_default.tres   couleurs de la vue de carte provisoire
    MapNames.gd           libellés affichés des cartes (les ids viennent de l'API)
    VisualCatalog.gd + visual_catalog.tres   catalogue des visuels du combat (valeurs reprises de GameScene.ts) :
    (les planches du bestiaire se chargent à la première lecture, plateau ouvert ou non ; `tests/BarreEnvoi.gd`)
      TowerVisual.gd      socle + arme pivotante, planche animée (Mage) ou image orientée (Mur)
      EnemyVisual.gd      planche 96 px (marche / mort / attaque), taille, décalage, barre de vie
    TextureCache.gd       chargement tolérant : asset absent → null → forme de repli
  ui/
    theme.tres            LE thème unique de l'UI (déclaré dans project.godot → gui/theme/custom)
    boot/ login/ home/    puis MapSelect, Hud, Coop, Versus, Leaderboard
  assets/                 HORS GIT, généré par scripts/sync-godot-assets.sh :
    bestiary/             planches des combattants Phaser
    sounds/               bruitages et musiques copiés de frontend-web/public/sounds
    baked/<carte>/        sol (ground.png) + décor (decor.json, textures/) exportés du vrai GameScene web
  tests/                  gdUnit4
```

## 3. Règles de conception (obligatoires dès le premier commit)

1. **La logique ne dessine pas.** `TickPlayer`, `Api`, `Stomp` n'accèdent jamais aux nœuds visuels. Ils émettent des signaux (`enemy_spawned`, `enemy_moved`, `tower_fired`, `castle_hit`, `wave_ended`…) auxquels les scènes visuelles s'abonnent. C'est la séparation modèle / vue, le pendant côté client de l'hexagonal du backend.
2. **Le visuel est une donnée.** Aucun chemin d'asset en dur dans les scripts. Un type d'unité est rendu via sa ressource `UnitVisual`, trouvée dans `visuals/catalog.tres`. Une refonte graphique = de nouveaux `.tres` et de nouveaux assets, pas de code.
3. **Un seul Theme.** Toute l'UI hérite de `ui/theme.tres`. Le HUD le complète avec `ThemeSolo`, et `ThemeMulti` pour la coop et le versus, construits au chargement : ses tailles suivent la fenêtre comme les `clamp()` du web et ne peuvent pas être figées dans un fichier. Aucune surcharge de style locale dans les scènes (`theme_override_*` interdit sauf exception justifiée en commentaire).
4. **Une seule conversion case ↔ écran** : `Grid.gd`. La taille de case est une constante unique.
5. **Mises en page en ancres et conteneurs**, jamais en positions absolues.
6. **GDScript typé partout** (paramètres, retours, variables). Les avertissements de typage sont des erreurs.
7. **Aucune règle de jeu côté client.** Si l'UI a besoin d'une règle (aperçu de pose, coût, cases constructibles), elle la demande à l'API. Ne pas recopier `frontend-web/components/game/constants.ts`.

## 4. Réseau

**REST** (même API que le web, JWT en `Authorization: Bearer …`) :
- `POST /api/v1/auth/register`, `POST /api/v1/auth/login`
- `POST /api/v1/auth/guest` (« Essayer sans compte »), `POST /api/v1/auth/guest/account` (l’invité crée un compte et garde sa progression)
- `GET /api/v1/maps` (ids) · `GET /api/v1/maps/{mapId}` (disposition : château, entrées, points de passage et chemin case par case de chaque voie, demi-largeur du couloir, aires élargies, couloir, cases constructibles, eau) · `GET /api/v1/maps/{mapId}/forecast?wave=N` (prévision saisonnière d'une vague) · `GET /api/v1/towers` (catalogue des tours) · `GET /api/v1/versus/sends` (envois du versus : coût, revenu passif) — **sources de vérité**, publiques en lecture (aucun token), partagées avec le web
- `POST /api/v1/games` · `GET /api/v1/games/{id}`
- `POST /api/v1/games/{id}/towers` · `…/towers/{towerId}/upgrade` · `…/towers/{towerId}/targeting`
- `POST /api/v1/games/{id}/waves/start` · `GET /api/v1/games/{id}/waves/next`
- `POST /api/v1/games/{id}/campagne/mission` reçoit le héros choisi (`heros`) et son ordre (`ordre`). La réponse contient la vague, le journal du héros et l’état final de la partie.
- `POST /api/v1/games/{id}/bonus/choose`
- Contrat de référence : OpenAPI exposé par springdoc (`/swagger-ui/index.html`).

**Pause et reprise en survie solo**

- Pendant le replay, le bouton du bandeau, P ou Start suspendent et reprennent la lecture. Le voile « Reprendre », Échap, Espace et Entrée permettent aussi de repartir. Les ennemis, les tirs et la météo restent sur l’image courante. Un conseil ne suspend jamais la vague. La campagne et le multijoueur n’ont pas de pause : Start y ouvre le menu.
- « x2 » dans le bandeau, V ou RT doublent la vitesse du replay, et y reviennent. `VitesseCombat` accélère l’horloge du moteur pendant la vague seulement : ticks, tirs, météo et animations restent synchronisés. La pause, la fin de vague et la sortie de l’écran rendent la vitesse normale. Le choix vaut pour les vagues suivantes de la même partie et du même écran. Le serveur ayant déjà joué la vague, le résultat ne change pas. `BruitagesRapides` joue alors un bruitage répété une fois sur deux : autant de sons par seconde qu’en x1. La coop et le versus sont en direct et la campagne se rejoue telle quelle : ils n’ont pas ce réglage (`tests/VitesseSolo.gd`).
- Après une fermeture ou un retour à l’accueil, « Reprendre la survie » est disponible sur l’accueil et sur le panneau du même duché dans « Survie solo ». Les deux accès relisent la partie avec `GET /games/{id}`. Le serveur a déjà simulé la vague entière. On retrouve les tours, les PV, l’or et le choix de bonus éventuel au dernier état enregistré. Le replay interrompu ne redémarre pas.
- `user://solo.cfg` ne garde que les identifiants de partie et de carte pour chaque couple serveur et compte. Une nouvelle survie créée avec succès remplace ce raccourci. Une défaite ou une partie inaccessible le retire. En cas d’erreur réseau ou de session expirée, il reste disponible. « Réessayer le bilan » relit l’état sans relancer la vague.
- Si la réponse au lancement d’une vague se perd (réseau, erreur 5xx, réponse illisible), le client relit la partie avant de rendre la main. Vague jouée : il affiche l’or, les PV, le renfort ou la défaite, sans replay, car le serveur ne conserve pas les ticks. Vague non jouée : elle peut être relancée. Si la relecture échoue aussi, « Réessayer » relit la partie et ne lance rien. La mission de Solkar suit la même règle.

**Renforts et défaite en survie solo**

- Le choix de renforts s’ouvre après le replay ou à la reprise d’une partie avec un choix en attente. Le serveur fournit les options, leurs libellés et leurs descriptions. Godot reprend les illustrations de `RewardIcon.tsx` et relit le plateau après le choix, car le renfort peut modifier les PV des tours. Si cette relecture échoue, « Réessayer la lecture » relit la partie sans soumettre le choix une deuxième fois.
- « Château tombé » affiche la vague de la partie et la meilleure vague du compte, rafraîchie via `GET /players/me`. « Nouvelle partie » relance une survie sur le même duché. « Classement » ouvre la modale sur le duché joué et sa fermeture rend la main au bilan. Aucun conseil ne s’affiche devant le bilan.
- Ces fenêtres reprennent le panneau bleu nuit, le cadre doré et le bouton cramoisi du HUD (`PanneauBilan`, `ActionRoyale`, `CommandeBilan`), et non le filigrane du web : choix de Kim du 2027-01-01. La synchronisation reprend les reliques et les icônes du web. En l’absence des images synchronisées, les textes et les commandes restent disponibles.

**Salons et conseils multijoueurs**

- Le salon propose les duchés de l’API en cartes illustrées avant la création, une image étant plus parlante qu’une liste déroulante. Après la jonction, il affiche les places des deux joueurs, la vignette, la saison et le nom du duché reçu avec le match. « Copier » vérifie le contenu du presse-papiers et propose une sélection manuelle en cas d’échec. « Quitter le salon » revient au choix de création ou de jonction du même mode.
- Au démarrage, le chat présente les quatre conseils coop ou les cinq conseils versus. « Suivant » avance au rythme du joueur et encadre le plateau ou la commande concernée. Le cadre s’éteint après 6 secondes ou à la première pose du joueur. Le conseil de bonus désigne le plateau, comme sur le web. Le chat partage le panneau du duché en coop et celui de l’adversaire en versus. Sur les formats compacts, « Discussion » ouvre ce panneau. Le fil ne montre qu’un conseil à la fois : le suivant remplace le précédent.
- Après l’envoi d’un message, le champ du chat rend les touches au jeu. Pendant une coupure, « Connexion perdue. Nouvel essai… » reste en bas du plateau jusqu’au premier état reçu, et une pose tentée explique pourquoi elle n’a pas lieu, sans que l’essai de connexion suivant efface cette explication (`tests/AvisMulti.gd`).
- Une reconnexion conserve l’étape. « Compris » retire les conseils pour la partie. « Passer le tuto » crée le marqueur local `user://heraut_desactive`, commun aux deux modes. Les messages des joueurs restent dans le fil.
- Le test isolé `tests/Multijoueur.gd` couvre les scènes, la copie manuelle, le changement de salon et les deux parcours du Héraut.

**Bonus en coop et en versus**

- Sur grand écran, le choix de bonus se range dans le pied, sur une ligne : en haut du plateau, il couvrait des cases de pose, notamment à Nordheim. Sur les formats compacts, le bandeau suit le haut du cadre de la carte. Le compteur vient de `pendingBonuses`. Seules les entrées de `bonusOptions` apparaissent, dans l’ordre du serveur. « Or », « Château » et « Tours » reprennent les textes courts des deux pages web. Chaque bouton conserve le nom accessible et la description du serveur. Un type inconnu affiche son libellé et la relique par défaut de `visuals/reliques.tres`, partagée avec le solo.
- Le bandeau ne prend pas le focus à son apparition. Tab ou la croix permettent de parcourir les commandes. Un clic, Entrée ou A transmet un seul choix. Les boutons attendent une baisse du compteur ou un refus. Après reconnexion, ils attendent le premier état de jeu sans renvoyer le choix. Le canal d’erreurs STOMP ne précise pas quelle commande a été refusée.
- `tests/BonusMulti.gd` couvre les deux scènes avec un transport en mémoire. Sur la boucle locale, deux clients Godot ont joué chaque mode avec deux bonus initiaux dans une copie de test du serveur. Refus, double validation, chat, coupure, reprise et dernier choix à la souris ont été vérifiés. Le gain naturel du palier et les appareils mobiles restent à vérifier.

**Fin de partie multijoueur**

- En coop, la fin ouvre le même bilan que le versus, avec la vague atteinte, « Rejouer » et « Retour au menu ». C’est un écart voulu avec `app/coop/page.tsx`, qui ramène au salon : ses commandes « Prêt » et « Démarrer » n’y servent plus.
- En versus, le bilan reprend `.royal-end`, avec le trophée ou la croix, un tableau de score à deux colonnes, « Rejouer » et « Retour au menu ». Seul `winnerId` indique le vainqueur. Sans verdict, le titre reste neutre. La vue privée finale apporte les vagues et les ennemis tués des deux joueurs. Si elle arrive après le message du salon, elle complète le bilan sans déplacer le focus.
- À la reconnexion, le client rejoint à nouveau le match par son code pour relire son état. Si la vue privée finale a été manquée, le salon fournit seulement la vague maximale et le vainqueur du duel. Un ancien tick ne peut plus réouvrir le plateau. Le chat, les conseils et les bonus se ferment dès la fin.
- `tests/FinMulti.gd` vérifie la reprise, les messages tardifs et la sortie unique. Deux clients Godot sur boucle locale ont échangé des messages dans chaque mode. Une copie de test du serveur donnait deux bonus et terminait la partie au tick 60, après coupure de l’invité au tick 48. Les essais couvrent le retour au menu au clavier et la sortie à la souris. Fin naturelle, manette physique et appareils mobiles non vérifiés.

**Atelier des tours en survie solo**

- `AtelierTour.gd` reprend `TowerWorkshop.tsx` et `fortifications.css` : tour animée sur son socle, aperçu de chaque niveau, caractéristiques actuelles et suivantes, PV, amélioration et priorité de tir. Il prend la place des défenses. Regarder un niveau ne change pas la tour.
- Les coûts et les niveaux viennent du catalogue, l’état de la tour de la partie. L’atelier émet des intentions et `Game.gd` appelle l’API. Un choix de priorité ne s’allume qu’après la réponse du serveur.
- Pendant la vague, l’atelier reste consultable sans réglage. Les PV des tours suivent les dégâts de siège du replay, dans l’atelier et sur les jauges du plateau. L’état relu en fin de vague fait foi.
- Le nom, le surtitre et le bouton répartissent leurs lignes dans `AtelierTour._tenir`, qui réduit le corps si un mot seul ne tient pas. Godot couperait ce mot, et l’export web coupe aussi aux espaces insécables. `tests/TextesAtelier.gd` mesure chaque texte pour chaque tour, niveau construit et niveau regardé.
- La carte du solo est découpée par `%Toile`, dans `CadrePlateau` : une portée au bord s’arrête au cadre doré, comme sur le canvas du web. `MapView` convertit la position depuis la zone écoutée, quel que soit le conteneur qui les sépare. `tests/PointageSolo.gd` clique, touche et vise à la manette de vraies cases en cinq tailles de fenêtre.
- Écarts avec le web : les petites capitales ne sont pas espacées, car le numéro du niveau passait sous la croix et le tableau débordait en 1280 px. « 100 or » reste sur une seule ligne. L’avertissement de berge inondable, propre à Godot, est conservé.
- `MesuresSolo` et `verifier-hud.mjs` comparent le titre, l’écart et le portrait à la feuille de style. `tests/AtelierSolo.gd` couvre les réglages, l’attente, le refus faute d’or et le siège. Captures comparées au web en 1280 × 720, 1440 × 810 et 1920 × 1080.

**Commandes de la survie solo**

`game/hud/CommandesBataille.gd` porte les règles de `GameControls.tsx` communes aux trois modes : une seule cible par appui, visée, parcours du HUD, son et aide. `CommandesSolo.gd` et `CommandesMulti.gd` y ajoutent leurs fenêtres et leurs actions. En solo, les commandes actionnent les boutons visibles du HUD. Seuls le choix d’une tour et le retour passent par un signal de l’écran, qui explique aussi un refus. Les commandes sont celles du tableau ci-dessous, avec quatre ajouts.

| Action | Clavier | Manette |
|---|---|---|
| Lancer la vague | Espace | X |
| Suspendre ou reprendre | P | Start |
| Passer de x1 à x2 et revenir | V | RT |
| Ouvrir le menu hors combat | Tab puis Entrée | Start |

- Un conseil affiché prend Échap, B, Entrée et A pour se fermer, sauf si un bouton est parcouru. Toutes les autres commandes restent disponibles.
- Le classement, le bilan, l’aide, le son, le menu et le voile de pause reçoivent les appuis avant le plateau, dans cet ordre de premier plan. Échap et B ne ferment jamais un choix de renfort.
- L’atelier d’une tour prend les flèches, la croix et la validation. Espace, P et les chiffres restent disponibles, car il n’est qu’à côté du plateau. Sur le web, il retient aussi Espace et P.
- B renonce à la tour choisie comme Échap. Sur le web, il ne fait que masquer la visée.
- Le conseil de Solkar garde la navigation native de Godot.
- « Commandes » dans le menu, ? ou Select ouvrent l’aide. En 1440 × 810, le panneau mesure 600 × 629 contre 600 × 628 dans Chrome, avec les mêmes textes. En 854 × 480, il défile jusqu’à « Fermer ».

`tests/CommandesSolo.gd` joue ces appuis sur l’écran complet avec un serveur factice : pose, fiche, aide, menu, vague, pause, renfort et campagne. Captures locales de la visée, du focus, du menu et de l’aide comparées au web en 1440 × 810. Manette physique non vérifiée.

**Commandes du multijoueur**

`game/multi/CommandesMulti.gd` distribue chaque appui à une seule cible de `Match.tscn`. Le code du salon et le chat gardent la saisie. Dans une fenêtre, les flèches et la croix parcourent ses commandes visibles et actives. B libère d’abord la saisie. Le panneau latéral prend la main seulement quand il recouvre le plateau. Start ouvre le menu sans interrompre le match.

| Action | Clavier | Manette |
|---|---|---|
| Viser | Flèches, ZQSD ou WASD selon le clavier | Stick gauche ou croix |
| Choisir une tour | 1 à 5, pavé numérique compris | LB ou RB |
| Valider, revenir | Entrée, Échap | A, B |
| Parcourir les commandes | Tab ou Maj + Tab | Y puis croix |
| Parcourir les envois en versus | Tab | X |
| Couper ou rétablir le son | M | LT |
| Ouvrir l’aide | ? ou « Commandes » dans le menu | Select |

Sans curseur, la première validation affiche la visée. La suivante passe par le même signal que le clic sur la carte. X déplace le focus sans envoyer de créature. Seuls les déplacements se répètent à la manette. Les boutons disponibles viennent des barres existantes et la validation reste au serveur.

`tests/CommandesMulti.gd` injecte des événements dans les deux scènes sans connexion. Comparaison locale des captures de visée, focus et aide avec la grille CSS et le tableau de `BattleHud.tsx` en 390 × 844, 854 × 480, 844 × 390 et 1440 × 720. L’aide Godot conserve des colonnes égales et des caractères de taille fixe. Sa hauteur et les retours à la ligne diffèrent du navigateur. Sur les fenêtres courtes, le tableau défile jusqu’à « Fermer ». La référence HTML isolée ne reproduit pas une partie Phaser complète. Manette physique, tactile sur appareil et exports mobiles et web non vérifiés.

**Formats du multijoueur**

Les pages `frontend-web/app/coop/page.tsx` et `frontend-web/app/versus/page.tsx` définissent le contenu. `BattleHud.tsx` et la cascade complète de `frontend-web/app/battle.css` définissent les panneaux. Dans Godot, `GrilleMulti.gd` affecte leurs emplacements et `BandeauMulti.gd` présente les données des snapshots sans commande de pause.

Sur grand écran, le style de référence est le HUD du solo, et non plus celui du web : mêmes cases, mêmes corps de texte, même bandeau. `MesuresMulti` part des emplacements du web, puis rend aux colonnes la largeur que le plateau laisse vide et agrandit les envois et le pied avec la hauteur de la fenêtre.

- **Le pied dit une chose à la fois** : le score du duel ou l’équipe de la coop, remplacés par la jauge du gardien quand il arrive. Quand le choix de bonus s’y ajoute, `PiedMulti` retire du détail (PV, puis longueur des noms) jusqu’à ce que la rangée tienne.
- **Un envoi trop cher se lit au prix**, en rouge, comme une défense. Le revenu gagné est écrit en vert à côté. Dans une fenêtre étroite, les portraits des envois rétrécissent ensemble pour que le prix et le revenu restent entiers (`tests/HudMulti.gd`).
- Un pseudo peut compter 50 caractères : il se coupe partout plutôt que de pousser un panneau.
- L’or compte jusqu’à sa nouvelle valeur, la bannière rebondit à chaque vague et la jauge bat quand le château menace de tomber. `MouvementReduit` coupe ces trois animations.
- `tests/HudMulti.gd` remplit les deux écrans au pire cas et vérifie sur neuf formats, du téléphone au 3440 × 1440, qu’aucun panneau ne déborde ni ne se chevauche.

| Format | Disposition | Envois du duel |
|---|---|---|
| Grand écran | Chat à gauche, plateau central, défenses à droite | Sous le bilan de l’équipe |
| Portrait et carré | Plateau, bilan, cinq défenses en ligne et accès au chat | Entre les défenses et le chat |
| Paysage compact | Bandeau horizontal, défenses à droite, accès au chat en bas | À gauche du plateau |
| Paysage très large et court | Bandeau à gauche, plateau sur toute la hauteur | Sous le bandeau |

Le contrôle hors ligne `node scripts/visual-export/verifier-hud.mjs` compare les grilles calculées par Chrome à `client-godot/tests/formats-web.json`. Il utilise les dépendances de `scripts/visual-export` et Chrome local ou `BENCH_CHROME`. `node scripts/tester-godot.mjs` vérifie les mêmes emplacements dans les deux modes avec `FormatsMulti.gd` et les contrôles effectivement disposés avec `DispositionMulti.gd`. Si le CSS change, vérifier les nouvelles dispositions dans la page du mode avant d’actualiser la référence et le client.

**STOMP** sur WebSocket brut `/ws` (pas de SockJS) :
- Trame `CONNECT` avec l'en-tête `Authorization: Bearer <token>` (comme `frontend-web/hooks/useCoop.ts`).
- Abonnements : `/user/queue/match`, `/user/queue/errors`, `/topic/match/{id}`, `/topic/match/{id}/chat`, et l'état de jeu : `/topic/match/{id}/state` (coop, plateau commun) ou `/topic/match/{id}/player/{playerId}` (versus : son plateau + résumé de l'adversaire, `VersusPlayerView`).
- Chaque trame se termine par un octet NULL (découpe en octets : une String Godot ne contient pas de caractère nul) ; heart-beat `0,0` (le broker simple de Spring n'en émet pas) ; reconnexion au bout de 3 s avec renvoi de tous les abonnements.
- `Origin` : le WebSocket natif de Godot (desktop, Android, iOS) n'envoie pas d'en-tête `Origin`, ce que Spring accepte (seules les origines présentes sont filtrées par `setAllowedOrigins`) ; l'export web est servi par le même domaine que l'API.
- Snapshots live (`/topic/match/{id}/state`, un par tick de 120 ms) : `SnapshotFeed` en fait des ticks pour `TickPlayer` en mode direct (retard borné à 3 ticks). Le snapshot ne dit ni pourquoi un ennemi disparaît ni qui vise qui : déduit pour le choix de l'animation seulement (présentation). Les PV des tours (`hp`, `maxHp`) viennent du snapshot, le catalogue ne sert qu'au profil de tir et à la portée. Il porte aussi les options de bonus (`bonusOptions`, libellés du serveur) quand un bonus attend.
- Robustesse : chien de garde (partie en cours sans snapshot depuis 4 s → connexion rouverte, pour une connexion restée « ouverte » sur un réseau mobile coupé ou une appli suspendue) ; trou dans le flux (> 8 ticks) → le plateau repart du snapshot reçu, sans animer de morts fictives ; code de la partie gardé dans `user://multi.cfg` et prérempli à la réouverture de l'écran (rejoindre une partie dont on est membre la reprend, `Match.addPlayer`), effacé en quittant ou à la fin.
- Détails du protocole de match : `docs/MULTIPLAYER.md`.

**URL du backend** : configurable (dev : IP du Mac sur le réseau local ou `10.0.2.2` depuis l'émulateur Android ; prod : `https://kcd-formes.fr`). En export web servi sur le même domaine, utiliser l'origine courante.

## 5. Prérequis backend

- [x] Exposer la disposition des cartes, cases constructibles comprises : `GET /api/v1/maps/{mapId}` (`GetMapLayoutUseCase` → `MapLayoutService` → `MapController`).
- [ ] Un verdict garanti avant envoi demanderait une requête de simulation propre à la partie. L’aperçu actuel est indicatif. Il consulte les cases et le catalogue du serveur, les tours déjà posées, l’or et les déblocages reçus. La rangée tampon visuelle du web ne figure pas dans le contrat. Godot respecte les cases transmises. Seuls le POST solo ou la commande STOMP valident la pose et débitent l’or. En coop, un autre joueur peut avoir dépensé l’or entre deux snapshots.
- [x] Catalogue des tours exposé par l'API : `GET /api/v1/towers` (`GetTowerCatalogUseCase` → `TowerCatalogService` → `TowerController`) : coût, profil de dégâts, déblocage (`unlockWave`, comparé au `bestWave` de `/players/me`), règle de pose (`OFF_CORRIDOR` / `ON_CORRIDOR`), plafond (`maxCount`, 6 murs) et stats par niveau calculées par une vraie `Tower`. La règle « sur le couloir » vit dans `TowerType.placedOnCorridor()`, lue par `PlaceTowerService` et par le catalogue.
- [x] Client Godot : barre de construction construite depuis le catalogue (coût, verrou « vague N », compteur de murs, grisée si l'or manque), Mur posé sur la route, Baliste proposée une fois débloquée, annonce des déblocages en fin de vague.
- [x] `frontend-web` branché sur `/api/v1/towers` et `/api/v1/maps` (`store/catalogStore.ts`, chargé une fois) : solo, coop, versus et `GameScene` ne recopient plus ni coûts, ni stats, ni portées, ni limite de murs, ni tracés, couloirs ou cases constructibles. `maps.ts` ne garde que la présentation (nom, biome, image). Les outils `scripts/visual-export` et `scripts/perf-bench` lisent le même catalogue (backend lancé, ou `--catalog`).
- [x] Mécaniques saisonnières exposées : la disposition d'une carte porte `bankCells` (berges inondables) et `seasonalRules` (intervalle des crues, pénalité de portée de la brume, multiplicateurs de grêle, d'or au printemps, de protection dans la brume) ; `GET /api/v1/maps/{id}/forecast?wave=N` donne la prévision d'une vague (crue, boue, brume, grêle). Le web ne recopie plus aucune zone ni constante (`seasons.ts` ne garde que les types et les thèmes) ; le client Godot l'affiche (`SeasonView`, solo et multijoueur).
- [x] Catalogue des envois du versus exposé : `GET /api/v1/versus/sends` (`GetSendCatalogUseCase` → `SendCatalogService` → `SendController`), lu dans `SendCatalog` comme `MatchService.sendCreep`. Le web ne recopie plus ni la liste, ni les coûts, ni les revenus (`app/versus/page.tsx` ne garde que les libellés). Plus aucune règle dupliquée côté client.
- [x] Connexion STOMP du client natif (sans `Origin`) acceptée par le vrai backend : partie coop Godot + web validée dans les deux sens (2026-10-10).

## 6. Assets et rendu

- Pixel art : filtre Nearest (réglage projet), rendu GL Compatibility (web + mobile).
- Les animations originales de Zahir, Nayla et Idriss sont dans `client-godot/visuals/heros/solkar/`. Pour chaque héros, les ressources Godot `recrue.tres`, `rare.tres`, `legendaire.tres` et `divin.tres` regroupent six séquences de six poses. Seuls le repos et le déplacement bouclent.
- Les poses sont orientées à gauche. Chaque cadre mesure 80 × 76 pixels et son point d’ancrage au sol est à (40, 62) depuis le coin supérieur gauche. Les événements du serveur déclenchent les attaques et les réactions. Les ressources d’animation définissent seulement les poses et leur cadence.
- **Le rendu reproduit le client web local.**
  - Sol et décor (terrain, emplacements, ruines, arbres, châteaux et portails peints par code) : **exportés du vrai `GameScene`** par `scripts/visual-export` (Chrome headless) — rien n'est redessiné à la main.
  - Tours et ennemis reprennent les planches et les métadonnées de `fortifications.json` et `bestiary.json`. Les flèches du château et de l’archer volent 90 ms et le carreau 110 ms. Sur le plateau HD, les 210 ms de la catapulte se répartissent entre le mouvement du bras (80 ms) et le vol de la pierre (130 ms). L’impact visuel attend leur arrivée. Les dégâts restent ceux du tick serveur.
  - Les planches communes aux quatre saisons se régénèrent avec `node scripts/fortifications.mjs` (40 × 64 pixels, 12 images). La guérite haute en bois puis en pierre porte une sentinelle verte. La baliste basse à treuil se distingue par ses branches larges, ses renforts métalliques et son carreau à empennage rouge. Les pivots montent à chaque niveau. Le recul et le retour au repos suivent le temps de jeu. Le mode mouvements réduits fige les poses des armes orientables.
  - Les cinq bruitages de tir et de contact sont communs aux clients. Pour les recréer hors ligne, lancer `node scripts/bruitages-siege.mjs` avec FFmpeg disponible dans le chemin ou indiqué par la variable `FFMPEG`.
  - Choix validé pour Godot, le rayon et l’impact du mage passent du bleu glacé `#8feaff` au bleu électrique `#52afff` puis au violet arcane `#e7a6ff`. Le sceau apparaît au niveau 2. Le rayon dure 142 ms et l’orbe revient au repos après 195 ms sans tir.
  - Une montée de niveau sur une tour déjà présente déclenche un échafaudage de 850 ms. Le premier état reçu et les répétitions ne le déclenchent pas. La pause du replay suspend tous ces effets.
  - `AmbianceSaison` reprend `initWeather` : 36 pétales ou feuilles, 90 flocons, 70 grains de sable, halo et chaleur de l’été. Aucun effet sur le jeu. `densite` réduit le nombre de grains pour un appareil modeste. La pause la suspend. Le halo et la chaleur ne sont plus figés dans le sol exporté : relancer `sync-godot-assets.sh` après cette évolution, sinon ils apparaissent deux fois l’été. Le balancement des arbres et les décors animés du web restent figés dans le sol.
  - `LevitationChevalier` reprend `hoverKnight` : le Chevalier noir flotte entre 8 et 16 pixels, son ombre rétrécit quand il monte et six particules tournent autour de l’anneau. Un décalage tiré de son identifiant évite que toute la vague monte d’un bloc. L’ensemble est tracé sous toutes les unités, sur les quatre cartes. `tests/ChevalierNoir.gd` couvre ces règles.
  - Si le système demande de réduire les animations, la météo, le château, les tours et les lévitations restent immobiles. L’éclat du château, l’échafaudage et les particules des tirs sont supprimés. Les frappes de siège restent sur une pose fixe. Les crues et la pluie ne suivent pas encore cette préférence.
  - Le château rougit 120 ms à chaque perte de PV reçue. Une réparation, la reprise d’une partie ou un changement de plateau ne déclenchent rien. Il passe à 25 % d’opacité quand la case visée, constructible, se trouve derrière ses toits. `tests/Chateau.gd` couvre ces cas.
  - En solo, les traces de `towerDamageEvents` et les auras de `bossAbilityEvents` rejoignent le même rendu que `sieges` en coop et en duel. Le serveur fixe la cible et le rayon. Une explosion produit une onde par assaillant et un impact par tour. La visée reste disponible jusqu’à la fin du geste, même après destruction de la tour.
  - `EffetsSiege` aiguille les coups vers `FrappesTroupes` (`strikes.ts`, `knightHit`) et `FrappesGardiens` (`boss.ts`), tracés au pixel près. `tests/Attaques.gd` les compare à `tests/frappes-web.json`, relevé du web par `node scripts/visual-export/releve-frappes.mjs --ecrire`. Écart voulu : la lance de la Veilleuse et le croissant du Seigneur gardent la forme du web, mais leurs couleurs claires ne sont plus recouvertes par l’ombre. `DragonSolaire` articule le cou et la tête à partir de la planche de Solkar ; ses écailles sont simplifiées. La jauge additionne les PV des gardiens présents. Le replay solo affiche aussi les tours étourdies et les flèches du château, dont les événements sont propres au solo.
  - **Écart voulu avec le web, la marche suit la distance parcourue** (`AllureEnnemi`, `EnemyVisual.image_marche`), pas le temps. `foulees` donne dans le catalogue la distance d’un cycle par variante, à recalculer avec toute nouvelle planche. `marche_inversee` corrige les planches du troll, du Troll des glaces et du sapeur, dont le pied posé avançait. La Veilleuse et le Chevalier noir volent, leur cycle suit le temps. Les quatre gardiens ont 24 images de marche différentes, tirées de leurs poses par `scripts/gardiens/marche.mjs` ; `marche-gardiens.test.mjs` vérifie que leur foulée correspond au recul du pied posé. Leur attaque et leur mort ont douze images chacune (`scripts/gardiens/combat.mjs`) ; à l’arrêt, l’aile et la queue du dragon bougent pendant le jet, ce que le web ne fait pas. `tests/Marche.gd` mesure le sens des pieds sur les planches.
  - Un ennemi frappe les pieds plantés, avec 16 pixels de retard au plus sur la position du serveur, puis la rattrape en marchant. Le dragon souffle sans s’arrêter : corps du cycle de pas, cou et tête articulés. Son jet dure 0,4 seconde de plus que sur le web et un feu lèche le pied de la tour. L’agonie se joue là où l’ennemi était affiché, en vol compris.
  - Le HUD solo reprend les dispositions de bureau de `frontend-web/app/battle.css`, y compris les seuils de hauteur (700 et 820 px) et le grand écran (1800 × 900). Il travaille en pixels CSS, puis se met à l’échelle de la fenêtre. Il ne connaît pas le rendu du plateau : `CadrePlateau` annonce la surface libre par `surface_changee` et l’écran y place sa vue. Le plateau utilise ce signal pour son rendu pixel art en 2.5D.
  - Portrait et paysage compact ne sont pas encore portés en solo. Sous 1001 × 571, la disposition de bureau est réduite en entier : tout reste accessible, mais trop petit pour un téléphone. Les emplacements de ces formats existent déjà dans `ZonesBataille`.
  - Écarts assumés avec le web : bords des panneaux au pixel entier (1,5 px au plus), corps de texte entiers, raccourci de la tour choisie dégagé de l’ornement du coin, la jauge du château reprend aussi les bandes du web en coop et versus. Comparé au web en 1280 × 720, 1440 × 720, 1440 × 900, 1680 × 1050, 1920 × 1080 et 2560 × 1440. Non vérifié sur un vrai écran Retina ni sur un appareil mobile.
  - Toute fenêtre ouverte par-dessus une partie utilise `PanneauBilan` et `MargesBilan`, avec `ActionRoyale` pour l’action principale. `HabillageBataille` charge les images et les polices dans le thème du projet. Sans elles, les couleurs de repli de `theme.tres` restent bleu nuit et or. Une telle fenêtre rejoint le groupe `voile`.
  - Choisir une défense ne déplace jamais les boutons, dans les trois modes. `TexteReserve` garde la hauteur du plus long texte possible, et la fiche du solo garde ses quatre lignes de chiffres, même pour le mur (`tests/BoutonsDefenses.gd`).
  - `Infobulles` remplace celles du moteur sur tous les écrans, à partir de `tooltip_text`. L’infobulle mesure 13 pixels logiques et se place à côté de l’élément, hors du groupe `plateau`. Elle ne répète pas ce que le panneau montre : une tour trop chère affiche seulement l’or manquant. `Nombres.francais` écrit 4 et 2,5. `PixelsCss` donne la taille d’un pixel logique, y compris sur un écran Retina. `tests/Infobulles.gd` couvre ces règles.
  - Le conseil de Solkar réutilise ses cadres, couleurs, polices et états de boutons. Les variantes sont déclarées dans le thème commun.
  - Profondeur : même règle que le web (`1 + pied / 100`), barres de vie au-dessus des unités, puis projectiles et impacts.
  - `Grid.CELL_SIZE = 40`, comme le web : tailles et positions en pixels reprises telles quelles.
- `node scripts/visual-export/verifier.mjs` contrôle les décors et leurs données après synchronisation. Vérifier également le rendu avec Godot local selon les règles de validation autonome du dépôt.
- **Ressources générées localement** : `client-godot/assets/` est ignoré par git. Les planches et décors proviennent du web actuel. Les visuels référencent les fichiers par **chemin texte** : sans eux (clone frais, CI, Codex), le jeu tourne avec des formes colorées au lieu de planter.
- Conséquence : un export qui doit contenir les vrais visuels se fait sur une machine qui a les assets (le Mac), ou après export des décors Phaser depuis les ressources versionnées.
- Les portraits originaux des quatre souverains sont versionnés dans `client-godot/ui/dialogue/portraits/`. Chaque duché (`valfleur`, `solkar`, `akagane`, `nordheim`) dispose d’une expression d’écoute et d’une expression de réaction. Les deux ressources par duché pointent vers une même planche.
- En survie solo, le panneau de Solkar propose « Mission de Solkar » à côté de la survie. Le conseil s’ouvre sur le plateau avant la création de la partie. Ses trois répliques mènent aux cartes de recrue de Zahir, Nayla et Idriss, puis le joueur peut déployer le héros ou le garder au palais. Pendant le déploiement, le client sélectionne la planche de recrue et affiche le nom et les PV d’après le journal du serveur. Chaque impact du journal déclenche un effet, et `impact.riposteEsquivee` déclenche la riposte de l’ennemi et le pas de côté du héros. Au palais, le journal du héros est vide.
- La scène instancie `res://ui/dialogue/DialogueSouverain.tscn` et appelle `afficher_replique(nom, replique, portrait)`. Le portrait occupe 96 × 96 pixels dans la résolution de base.
- Le tutoriel de survie solo reprend le panneau du bilan, en bas de la colonne de gauche. Sans voile, il laisse libres le plateau, les défenses et « Lancer la vague ». Une seule bulle s’affiche par moment calme : ouverture, pose, sélection d’une tour ou fin de vague. Elle se ferme par « Compris ! », Échap, Entrée, A ou B, jamais par un clic à côté. Un conseil pas encore lu au lancement revient après la vague. Chaque type de tour est présenté après sa première pose réussie. Pendant la vague, un ennemi jamais vu s’annonce sans pause dans le bestiaire : titre « Nouvel ennemi », case allumée et conseil à la place de la fiche. Deux annonces sont séparées d’au moins 6 secondes (`tests/ConseilsSolo.gd`). Les astuces saisonnières lisent le catalogue et les prévisions du serveur. Le menu de partie permet de couper les conseils ou de les revoir depuis le début. Les préférences sont stockées dans `user://tutoriel.cfg`, par identifiant de compte. La première mission de Solkar garde ses propres consignes.
- **Provisoire (spike)** : résolution de base 640×360, étirement `canvas_items`, aspect `expand`, paysage forcé (capteur). À confirmer à la fin du spike.
- Taille des cibles tactiles : portée par les marges des StyleBox du Theme, pas par des tailles posées nœud par nœud.
- L’accueil et le pseudo reprennent la police Grenze du web. Les descriptions, les chiffres et les commandes utilisent Alegreya (licence OFL), romaine calligraphiée accordée à Grenze : `frontend-web/app/fonts/Alegreya.woff2`, partagée par le site et le jeu. `scripts/polices/preparer-alegreya.py` la prépare : chiffres alignés, minuscules agrandies pour les petites tailles, hauteur de ligne fixée. Grenze vient de la compilation Next : compiler `frontend-web` avant la synchronisation. Godot charge leurs ressources importées dans l’éditeur comme dans l’export web.
- L’accueil garde le titre et l’illustration du web, puis suit la maquette approuvée par Kim le 2027-01-01 : un panorama en relief pour le titre et le menu, un plateau 3D pour choisir son duché. Il quitte volontairement la référence web.
- `ReliefAccueil` place l’illustration en plusieurs plans dans une vue 3D : les terres sur une surface en profondeur, le château volant, les lanternes, la brume et les rochers. La caméra glisse avec le pointeur et décentre son objectif au lieu de tourner, pour garder le dessin droit.
  - « Survie solo », « Coopération » et « Versus » traversent les nuages (`DecorAccueil`, états `Passage`) jusqu’à `ui/home/plateau/PlateauDuches`. Les quatre duchés y sont posés côte à côte avec les sprites du jeu et l’ombre d’un seul soleil. `AmbianceDuches` règle la lumière de chaque saison. Un demi-tour pendant la traversée est accepté.
  - `ChoixDuche` montre le panneau du duché visé et la barre des blasons. Il ne parle pas au réseau : `Home.gd` lui donne les cartes du serveur. Une carte inconnue de l’accueil reste jouable, sans blason propre ni vue rapprochée. Le choix est gardé dans `Router.current_map_id`. Les voies et l’aperçu de la carte ne sont plus montrés avant la partie.
  - Le relief du plateau vient de `ReliefDuche`, qui partage avec `TerrainHd` les couches et le mailleur de `CouchesTerrain`. Ses sols (`sol-*.png`, versionnés) sont peints par le même `peindre-terrain.mjs` que les cartes. Les falaises, les arbres et les rochers sont ceux de `visuals/hd2d/`. Repeindre après tout changement de `ReliefDuche`, de la route ou du décor de `PeuplementDuches`. `tests/ReliefDuche.gd` vérifie la route plane, la jonction des duchés sous les rivières et les arbres au sec.
  - Toutes les mesures de ces écrans se comptent en `DecorAccueil.unite()`, un centième de la largeur de l’image, bornées par `ThemeAccueil` pour rester lisibles dans une petite fenêtre. `FeuilleAccueil` ne défile que si la fenêtre est trop petite. `tests/ChoixDuche.gd` le vérifie sur sept formats.
  - Les plans sont versionnés dans `client-godot/ui/home/panorama/`. Ils sont découpés dans `frontend-web/public/home/duches.png` : si cette illustration change, il faut les redécouper.
  - Le polish du 2027-01-02, demandé par Kim, quitte la maquette sur quelques points :
    - `CurseurMenu` fait glisser un ruban sombre et deux épées derrière la commande choisie, et pose une ombre entre le menu et le paysage.
    - Le formulaire de compte laisse la gauche au château (`Cadrage.COMPTE`) dès que l’écran fait 1,45 fois sa hauteur. Sinon il reste au milieu. Deux onglets passent de l’inscription à la connexion, un œil montre le mot de passe, et un champ oublié reprend la main.
    - Derrière un livre, le paysage devient flou et sombre (`DecorAccueil.estomper`). Le flou se calcule sur une image quatre fois plus petite (`estompe.gdshader`), car en plein écran il ralentissait les PC modestes.
    - `VignetteDuche` découpe un coin du panorama derrière les ennemis du bestiaire et les défenses de l’arsenal. Aucune image n’est ajoutée.
    - Pétales et feuilles tournoient, la neige est ronde : paramètre `forme` de `poussieres.gdshaderinc`. À 0, le nuanceur garde les pixels carrés.
    - Ces mouvements s’arrêtent si le navigateur préfère les mouvements réduits.
  - `PreparationAccueil` évite une image figée à l’ouverture. L’écran de démarrage lit les scènes en arrière-plan, puis dessine le panorama et le plateau hors de l’écran, un nuanceur par image, pendant que sa jauge avance. Les nuanceurs restent ensuite en mémoire pour le retour d’une partie. Un nouveau plan est pris en compte sans rien déclarer.
  - Sur le web, l’écran d’attente de `web/page.html` reste devant pendant cette préparation. Sa jauge couvre le téléchargement, puis les étapes que `Boot` lui transmet. Elle montre les mêmes images que `Boot` : titre, château et rochers, copiés par `scripts/exporter-jeu-web.sh`. Il se lève quand l’accueil est en place, ou si le serveur ne répond pas.
  - Sous 700 px de haut, la fiche d’une tour resserre ses écarts et réduit la vitrine pour tenir sans défiler (`MesuresSolo.atelier_serrage`). Ses textes secondaires restent dans les infobulles.
  - `FinesseImage` réduit la finesse du relief, à l’accueil comme en combat, après trois secondes sous 42 images/s. Le HUD et les cases visées ne changent pas. En combat, `PlateauHd` retire aussi les lampes au deuxième cran et les ombres portées au troisième, sans descendre sous 60 % de la finesse. L’écran de choix retire ses ombres portées dès le premier cran.
  - `PlateauHd.ajuster` calcule le plateau au pixel près de son affichage, au plus à deux pixels par point de la carte. L’échelle compte l’étirement de la toile de 640 × 360 à la fenêtre (`get_final_transform`), que `get_screen_transform` ignore. Toujours contrôler la netteté avec un écran de densité 2 en plus de la densité 1.
  - Le halo (`glow`) du moteur n’est pas utilisé en combat : il prenait près de la moitié du temps de la carte graphique sans différence visible. Les lanternes et les portails ont leurs propres lueurs.
  - Mesuré le 2027-01-02 dans Chrome sur un Mac M4, au repos sur la carte du printemps, temps médian de la carte graphique avant et après : 12,4 puis 4,5 ms en 1280 × 720. En 1455 × 800 de densité 2, le coût reste comparable pour 1,7 fois plus de pixels : 13,2 ms avant, de 9,6 à 14,9 ms selon les mesures après. Aucun PC à carte graphique intégrée n’a été mesuré.
  - Un nuanceur de terrain ne touche ni `ALPHA` ni `ALPHA_SCISSOR_THRESHOLD` : la carte graphique écarte ainsi les surfaces cachées.
  - Les grandes illustrations peintes (`fond.webp`, `souverains.png`, `planche-souverains.png`, `duches.png`) sont importées avec une légère compression. Les sprites restent sans perte.
  - En rendu Compatibility, un nuanceur `unshaded` lit et écrit en sRGB. `accueil.gdshaderinc` fournit `lineaire()` et `afficher()` pour additionner les lumières correctement.
  - Les assaillants, portails, oiseaux et salves de `WarMap` sont dessinés à 25 images/s dans un calque 2D, posé ensuite sur le même relief.
- Sur le web, le décor et les portraits restent fixes si le navigateur préfère les mouvements réduits. Depuis l’accueil, le bestiaire montre les fiches du web et le Gardien saisonnier du terrain sélectionné. L’arsenal utilise les planches de tours par saison, et les stats, coûts et déblocages du catalogue serveur. Il sert à la consultation.
- Le jeu s’ouvre sur son titre avec « Jouer ». Sans session, « Essayer sans compte » lance une survie en un clic (`Session.invite`) ; pour un invité, le bouton du compte, la coop et le versus mènent à l’inscription, et le bilan la propose. Sans session, « Jouer » ouvre le formulaire dans le panneau de droite : inscription à la première visite, connexion si un compte a déjà servi sur l’appareil. Avec une session, elle mène au menu. Une phrase explique le mode visé. Les fanions du classement, du bestiaire et de l’arsenal portent leur nom en permanence. Échap revient du menu au titre.
- Avant la connexion, la caméra recule depuis le château et le titre reprend le reflet de `kingdom.css`. Le script de synchronisation exécute `awakening.ts` et `skyDragon.ts` hors navigateur pour exporter les salves, les poses et la trajectoire du dragon dans `client-godot/assets/accueil/`. Godot les rejoue dans le panorama. Les salves se limitent à l’ouverture, et le dragon passe aussi sur le menu.
- Le cadre reprend les proportions de `kingdom.css`. Le panorama couvre tout l’écran. Le fondu du bas garde les commandes lisibles.
- Sur les trois plateaux, le survol montre la silhouette avec le coût. Une case refusée devient rouge, et le motif ne s’affiche qu’au clic, en bas du plateau. Une tour existante prend la priorité avec un cadre crème. La sélection persiste en doré et disparaît si la tour est détruite. La portée tient compte de la brume affichée. Les pointillés turquoise indiquent le gain du niveau suivant pendant la préparation solo.
- Un clic ou un tap se valide au relâchement sur la même case. Glisser, cliquer sur un mur ou fermer une inspection ne lance aucune construction. En solo, la fiche reste consultable pendant la vague. En coop et versus, retoucher la tour sélectionnée ferme son inspection.
- En bataille solo, les touches physiques de la rangée numérique et du pavé numérique sélectionnent les défenses dans l’ordre du catalogue. Échap ferme d’abord la boîte de classement, annule la confirmation de redémarrage ou ferme la fiche de la tour, puis efface la sélection de défense.
- Les effets et les morceaux sont copiés depuis `frontend-web/public/sounds/`. La musique du conseil et les transitions en combat reprennent les pistes du web. Les bus conservent leurs volumes séparés et les réglages sont persistés dans `user://`.

### Plateau jouable — pixel art en 2.5D

Depuis l’accueil, lancer une survie, une coopération ou un versus. Les quatre duchés utilisent automatiquement le relief dans `Game.tscn` et `multi/Match.tscn`. En versus, la miniature adverse reste schématique. La scène de combat utilise la lumière du jour en survie et le crépuscule en campagne à Solkar.

`MapView` installe `PlateauHd` dans le rectangle du HUD. Chaque partie a son propre monde 3D. La disposition et les cases viennent de la partie, seuls les motifs du décor proviennent de l’export local. `CadreHd` projette les cases et retrouve celle du pointeur. La face d’un talus désigne la route ou l’eau qu’elle borde, pour que toute la voie réponde au clic. Le curseur, les portées, les murs et les aperçus de pose utilisent le même cadrage. `SeasonView` applique les effets au sol sur les reliefs et place les précipitations devant les unités.

`BattleView` transmet les tours et l’état du château. `CombatHd` écoute le même `TickPlayer` que le HUD. Une mise à jour des PV conserve les animations. Une reprise de flux efface les anciennes unités. `tests/PlateauJouable.gd` vérifie les clics sur les cases des quatre cartes dans les trois scènes, ainsi que l’ajout, la conservation et le retrait des tours.

#### Météo et vie du décor

- `IntemperiesHd` dessine la crue, la boue et la brume. `SeasonView` lui transmet les cases du serveur, un masque d’un pixel par case les porte jusqu’aux nuanceurs. Une case absente du snapshot reste sèche, à un liseré de 0,1 case près, même dans le creux d’un coude. Le masque de la crue indique aussi la direction et la distance du lac : le premier quart de la montée soulève ensemble le lac, les barques, le ponton et les canards. La surface gagne ensuite les seules berges signalées, puis se retire par le même chemin. Les reflets traversent la jonction. En automne, trois voiles de brume se soulèvent au-dessus des terrasses et laissent les voies lisibles. Les sillons de la boue retiennent des reflets, des feuilles et les impacts de pluie.
- `TerrainHd` donne sa forme au paysage : six couches empilées, du lit de la rivière aux crêtes, chacune bornée par un contour naturel. Les cases gardent la hauteur de la disposition reçue. Seul le tracé des talus s’arrondit, sans mordre sur le milieu de la voie. `EauxHd` ajoute la rivière au pied du plateau, la chute et son bassin, gelés à Nordheim. La chute de chaque duché se règle dans `SaisonHd` (`chute`, `eau`).
- `BoisHd` plante six essences et trois rochers par duché. La taille d’un arbre suit la place libre derrière lui : une cime ne cache ni emplacement, ni voie, ni vortex. Rien de haut ne pousse devant une entrée. `tests/TerrainHd.gd` vérifie ces règles et la hauteur des cases.
- Les ennemis, les héros et le vortex avancent de 0,62 case vers la caméra dans la seule profondeur (`AVANCE_UNITE`). Le rebord d’une terrasse ne leur coupe plus les jambes dans les voies étroites de Nordheim. Leur position à l’écran ne change pas et une tour placée devant eux les cache toujours.
- Les lanternes, les feux, les cristaux et les portails posent un halo au sol (`ReliefHd.luire`) sans ajouter de lampe au moteur.
- `ReliefHd` porte les flaques de pluie, l’ombre des nuages et le sable ou la neige que le vent pousse au ras du sol. Ces effets vivent dans la matière du terrain, sans appel de rendu en plus.
- `VegetationHd` sème herbes, fleurs et buissons, jamais sur un emplacement de tour. Sur la voie, seules quelques herbes basses poussent au pied des parois. `SoufflesHd` ajoute fumées, braises et éclats de glace. `VolsHd` fait passer les oiseaux, les papillons et les tourbillons au fond du plateau.
- Les portails occupent le prolongement extérieur des routes, à 1,58 case du bord. Les arches pivotent de 32° vers le plateau sur deux marches, avec une tranche de pierre. La caméra réserve une marge pour le socle. Les unités apparaissent toujours aux positions du serveur. À chaque arrivée près d’une arche, `VortexHd` fait jaillir trois filets de magie jusqu’à la case d’entrée et y ouvre un gouffre à la couleur du portail. L’ennemi en sort en grandissant pendant 0,38 s, sans que sa position, sa jauge ou la visée des tours changent. Le gouffre reste ouvert tant que les arrivées se suivent, puis se referme. La pause le fige, le mouvement réduit le désactive et une reprise en cours de vague ne le rejoue pas.
- Les terrasses extérieures prolongent le décor de combat. `PromeneursHd` les peuple : rondes de veilleurs, marchandes, enfants qui se poursuivent, ouvriers au travail et bavards, avec l’animal local. Les scènes de `SCENES` occupent aussi les cases libres de la carte. Une scène qui toucherait une voie, l’eau, une berge ou un emplacement de tour de la disposition reçue est écartée. Personne n’est interactif. `VestigesHd` reprend sur les ruines le losange des anciennes routes royales. La pulsation, les promenades et le balancement du blé se figent en mouvement réduit.
  - À Akagane, la porte du gué en ruine rappelle le passage des convois. Le camp d’Hotaru rejoint le village derrière le palais. `AkaganeHd` dessine ses tuiles, ses maisons de bois, son torii et sa pagode. Un renard traverse le flanc ouest.
  - À Solkar, le palais se recentre sur la case d’arrivée. `SoukHd` dessine les terrasses, les coupoles et les étals de la ville marchande. Le puits de la halte, les colonnes du temple et le dromadaire évoquent le refuge du Dragon.
  - À Valfleur, `DomainesHd` dessine les deux domaines céréaliers et leurs porteurs, sur des paliers étagés. On retrouve les chariots de grain, un aqueduc effondré, le ponton des passeurs et une oie.
  - À Nordheim, les feux de la Veilleuse, les traîneaux, les stèles brisées et les rennes évoquent le passage des blessés dans le col.
- Les réglages d’une saison sont dans la rubrique `vie` de `SaisonHd`, les petits dessins dans `MotifsVie` et les emplacements des haltes dans `OrnementsHd`. Les nuanceurs partagent `nature.gdshaderinc` et reçoivent leur grain de `NatureHd.matiere`.
- Le mouvement réduit fige l’eau, le vent et les vols, et retire la fumée. Il est relu avant la construction du plateau.
- `PalaisHd` fond le pied du château dans le terrain : ombre de contact, puis herbe et fleurs au printemps, sable en été, feuilles en automne, neige à Nordheim (`pied_palais`). Pas de socle visible. Il reste plein : un ennemi qui arrive aux portes passe derrière lui 1 à 3,4 secondes selon sa vitesse, puis disparaît, et sa barre de vie reste au premier plan. À Nordheim, `recul_palais` décale son dessin de 1,6 case vers la droite, au bord de la voie, pour dégager le croisement. La case du château, les voies et les emplacements restent ceux du serveur, et le cadre s’élargit d’autant. Le château du printemps est le seul dessiné de face, parce qu’il est au centre. `tests/PalaisHd.gd` couvre la place et le pied.
- `SeasonView` garde le rendu du web pour un plateau sans relief. `tests/Rives.gd` et `tests/DecorVivant.gd` vérifient les contours, la montée et le retrait de l’eau, le changement de boue, la place de la végétation et le mouvement réduit.

### Scène témoin — pixel art en 2.5D

`game/bench/TemoinHd.tscn` montre la direction retenue par l'[ADR 0003](adr/0003-rendu-2d-hd.md). Elle n'est reliée à aucun écran du jeu et n'utilise aucun serveur. Elle rejoue sur chacune des quatre cartes une vague 10 calculée par le moteur du backend et enregistrée dans `game/bench/temoin_hd/`.

- Lancement : `./scripts/essayer-2d-hd.command`. Le script copie les sprites du web puis ouvre la scène. « Autre saison » change de carte, `-- --carte spring` en ouvre une directement (`desert`, `spring`, `autumn`, `fourche`).
- `game/hd2d/` sépare le cadrage et le pointeur (`CadreHd`), le terrain (`ReliefHd`), les sprites éclairés (`PlancheHd`), le combat (`CombatHd`), les tirs (`EclatsHd`), la lumière et les grains portés par le vent (`AmbianceHd`), les réglages de chaque saison (`SaisonHd`) et les barres de vie (`JaugesHd`).
- `PlancheHd.cerner()` détache les unités, les héros et les tours d'un décor chargé par un trait sombre d'un pixel de tour. Le décor n'en reçoit pas, pour rester en retrait. Le trait vient de `planche.gdshader`, sans retoucher les sprites. Un corps qui se dissout le perd (`effacer_contour()`), et le nuanceur l'épargne à un pixel isolé : cernés, ils feraient des taches noires.
- Les ennemis jouent les mêmes gestes qu'en 2D. `GesteEnnemi` et `AllureEnnemi` choisissent l'image et le pas. `FrappesHd` trace les coups d'`EffetsSiege` sur une toile face à la caméra (`ToileHd`), avec un pixel de la même taille que sur le plateau. `DragonHd` assemble le dragon au cou dressé. Ne pas écrire d'effet d'attaque propre au rendu pixel art en 2.5D. `tests/CombatHd.gd` vérifie la couleur du coup de chaque ennemi et le lien entre les pas et la distance.
- Les décors originaux de `visuals/hd2d/<carte>/` viennent du code du web, découpés par `node scripts/visual-export/hd2d.mjs --map <carte>`. Le sol et la falaise (`terrain.png`, `falaise.png`) sont peints par `node scripts/visual-export/peindre-terrain.mjs <carte>` à partir du relief calculé par `TerrainHd`, les arbres et les rochers par `node scripts/visual-export/peindre-arbres.mjs`. Palettes, pavages et semis sont dans `duches-peinture.mjs`. Relancer `peindre-terrain.mjs` après un changement de carte ou de relief.
- `tests/CadreHd.gd` vérifie sur les quatre cartes que le pointeur désigne la case affichée en 1920 × 1080, 2560 × 1080 et 1280 × 1024.
- Mesure : `godot --path client-godot res://game/bench/TemoinHd.tscn -- --mesure` affiche la durée des images et le nombre d'appels de rendu. Dans un export web dont cette scène est la scène principale, ajouter `?mesure` à l'adresse : le résultat s'affiche à l'écran. Chiffres dans l'ADR 0003.
- Le témoin hors ligne ne permet pas la pose de tours ou de murs. Ses enregistrements ne contiennent pas l’état de la météo. Tester ces interactions en partie depuis l’accueil.

## 7. Tests, CI, distribution

### Vérification locale

Depuis la racine, avec Godot 4.7 et Node disponibles, utiliser les commandes suivantes.

```bash
node scripts/visual-export/verifier.mjs
node --test scripts/*.test.mjs scripts/visual-export/*.test.mjs
node scripts/tester-godot.mjs
```

Sur un clone neuf, sans les sprites ni les décors exportés, lancer le backend puis `./scripts/preparer-tests-godot.sh` avant les deux dernières commandes (`verifier.mjs` contrôle les décors, absents dans ce cas). Ce script copie les planches versionnées et enregistre les cartes et les tours servies par le backend. Aucun test n’est sauté.

La CI (`.github/workflows/godot-ci.yml`) fait exactement cela sur chaque PR qui touche le client, les scripts, le web ou le backend et avant chaque déploiement. Elle exporte ensuite le jeu avec ses vrais visuels et l'ouvre dans Chrome ; `deploy.yml` publie cet export. Les fichiers `client-godot/tests/*.gd` et `*.test.mjs` sont découverts : un nouveau test n’y demande aucun réglage. Elle ne vérifie ni les pixels, ni les sprites, ni les décors exportés. La version de Godot et sa somme de contrôle sont fixées en tête du workflow.

Le dernier contrôle copie le projet et les ressources dans un répertoire temporaire, sans cache, export, extension MCP ou surcharge réseau locale. Il isole les préférences et la session, importe le projet puis lance chaque script autonome de `client-godot/tests/` dans un processus distinct. Chaque étape dispose de 45 secondes. Une erreur moteur même avec code zéro, une expiration ou un test en échec font échouer la commande. Consulter les avertissements. Le test de placement nécessite les cartes du backend, enregistrées par `preparer-tests-godot.sh` ou `sync-godot-assets.sh`. Ne pas publier ces ressources.

Pour une modification visuelle, compléter par une inspection locale du jeu avec les mêmes données et instants de comparaison. Suivre la section « Validation autonome » de [AGENTS.md](../AGENTS.md). Ne jamais déduire une validation graphique des seuls tests sans affichage.

### MCP local facultatif

Codex et Claude Code utilisent le même éditeur War Seasons via le serveur `godot`. Sur le Mac configuré, ouvrir le projet avec `./scripts/ouvrir-godot-mcp.command`. Le lanceur vérifie le port et les éditeurs déjà lancés avec le chemin du projet. Si le projet est déjà ouvert sans écoute MCP après le démarrage, enregistrer les changements, fermer cet éditeur et le rouvrir avec le lanceur. Le lanceur rend GNU `timeout` accessible au processus Godot pour les tâches headless. Vérifier la connexion via `codex mcp get godot` (configuration), `claude mcp get godot` (état) puis `get_project_info` (projet actif). Si le serveur était absent au démarrage du client, reconnecter le MCP ou rouvrir le fil après ouverture de l’éditeur.

L’extension [rackrot/godot-mcp v0.1.1](https://github.com/rackrot/godot-mcp/tree/v0.1.1) est installée localement dans `client-godot/addons/godot_mcp/`. Son activation dans `project.godot` et le port sont propres au poste. Vérifier le diff avant tout commit. Le relais local `.codex/godot-local.mjs` communique en stdio et lit à chaque requête le jeton renouvelé par l’éditeur dans `.godot/godot_mcp/headers.json`. Il contacte exclusivement `http://127.0.0.1:6581/mcp`. Ne pas partager le jeton. Garder les configurations machine hors Git. Pour désactiver le service, fermer l’éditeur ou désactiver le plugin dans les paramètres du projet. Les tests fonctionnent sans MCP.

### Distribution web et cibles mobiles

- Exports Godot en mode headless (`godot --headless --export-release <preset> <sortie>`).
  - Export web → fichiers statiques servis sous `/jouer/` par le conteneur `jeu`. `./scripts/exporter-jeu-web.sh` le prépare dans `docker/jeu/export` après `sync-godot-assets.sh`, et `node scripts/visual-export/essai-jeu-web.mjs <adresse>` vérifie qu'il démarre et qu'un bruitage arrive réellement à la sortie audio. Les bus sont déclarés dans `default_bus_layout.tres` : créés par `AudioServer.add_bus`, ils rendent l'export web muet (Godot 4.7).
    - `web/page.html` est la page du jeu : chargement, message en cas d'échec, renvoi vers Phaser des téléphones, des iPad et des navigateurs sans WebGL 2. Ajouter `?essai` à l'adresse garde Godot, pour l'essayer sur un téléphone.
    - Les musiques privées ne sont pas dans l'export : `Sound.gd` les lit sous `/sounds/`. À la première ouverture, `Session.gd` reprend la session de la version Phaser.
    - `HTTPRequest.accept_gzip` doit rester faux sur le web : le navigateur a déjà décompressé la réponse, et Godot la perdrait en recommençant. Ce défaut n'apparaît que derrière Traefik, qui compresse l'API.
  - Cible Android → APK signé (keystore en secret CI), servi en téléchargement comme celui d'Equilibre.
  - Cible iOS : Xcode sur le Mac, compte Apple Developer seulement au moment de publier.
- **Visuels réels** : `./scripts/sync-godot-assets.sh` (prérequis une fois : `cd frontend-web && npm ci`, `cd scripts/visual-export && npm install`, Google Chrome ; à chaque fois : backend lancé, `docker compose up -d`, qui sert la disposition des cartes — autre adresse : `API_URL=…`) puis l'import ci-dessous. Sans ça : formes colorées.
- **Après un clone (ou si `.godot/` a été supprimé)** : `godot --headless --path client-godot --import` une fois, sinon les `class_name` (ApiResult, DTO…) ne sont pas encore enregistrés et les autoloads échouent au parsing. Ouvrir le projet dans l'éditeur a le même effet.
- Lancer en local (backend sur `localhost:8080`) : `godot --path client-godot` (ou ouvrir `client-godot/project.godot` dans l'éditeur, F5).
- Vérifier que tout compile sans erreur : `godot --headless --path client-godot --import`.
- Après import, `godot --headless --path client-godot --script res://tests/PauseReplay.gd` contrôle les pauses, l’interpolation, la fin de vague et le direct. `godot --headless --path client-godot --script res://tests/RepriseSolo.gd` contrôle la relecture, les bonus, les réponses invalides, les erreurs réseau et l’isolation des comptes et serveurs dans un fichier temporaire.
- `tests/RepriseVague.gd` ouvre l’écran solo face à un serveur HTTP local qui coupe la réponse avant ou après avoir joué la vague.
- `tests/MesuresSolo.gd` compare les tailles du HUD solo à `tests/mesures-solo.json`, calculé par Chrome pour onze fenêtres. `node scripts/visual-export/verifier-hud.mjs` contrôle cette référence ; après un changement voulu de `battle.css`, l’option `--ecrire` la met à jour. `tests/DispositionSolo.gd` contrôle le HUD réellement disposé : panneaux sans recouvrement, or manquant, gardien et avis.
- Après import, `godot --headless --path client-godot --script res://tests/BilanSolo.gd` vérifie les renforts reçus du serveur, la relecture après erreur, les données de défaite et ses deux actions.
- Après import, `godot --headless --path client-godot --script res://tests/Placement.gd` contrôle les indications du catalogue, les clics d’inspection et le pointage sur une carte redimensionnée.
- Après import, `godot --headless --path client-godot --script res://tests/Siege.gd` vérifie les traces solo et multijoueur, les ondes, la visée du dragon et la jauge de plusieurs boss.
- Test sur téléphone en dev : surcharger l'URL dans `project.godot` (`network/api_base_url.android="http://<IP-du-Mac>:8080"`). Android bloque le HTTP en clair par défaut : à vérifier au premier export.
- **Exports** (préréglages dans `client-godot/export_presets.cfg`, sans secret ; à lancer sur une machine qui a les assets) :
  ```bash
  mkdir -p client-godot/build/android client-godot/build/web && touch client-godot/build/.gdignore
  godot --headless --path client-godot --export-debug "Android" build/android/war-seasons.apk
  godot --headless --path client-godot --export-release "Web" build/web/index.html
  ```
  Android : arm64, permission INTERNET, API de prod (`network/api_base_url.android`). Web : sans threads (pas d'en-têtes COOP/COEP), `index.wasm` ≈ 40 Mo non compressé (≈ 10 Mo gzip), `index.pck` ≈ 19 Mo avec les assets (≈ 11 Mo gzip).
- **Test des tours** — en mode debug, choisir « Test des tours » à l’accueil ou avant connexion. Sur Mac, [essayer-tours.command](../scripts/essayer-tours.command) importe les classes et ouvre directement le plateau. L’essai utilise le même aperçu que le solo, sans déblocage par compte ni débit. Les prix sont indicatifs. Sélectionner une tour posée pour comparer ses niveaux. Un clic à côté ferme la fiche. « Annuler » retire la dernière pose. Changer de carte ou choisir « Tout retirer » vide le plateau.
  - L’export des décors enregistre les réponses publiques des cartes et du catalogue dans `client-godot/assets/baked/placement.json`, hors Git. L’essai lit cette copie hors ligne et ne crée aucune partie. Après import, `godot --headless --path client-godot --script res://tests/EssaiPlacement.gd` vérifie le parcours de pose sur chaque carte.
- **Essai de siège hors ligne** — sur Mac, double-cliquer sur [essayer-boss.command](../scripts/essayer-boss.command) ou exécuter `./scripts/essayer-boss.command`. Le lanceur importe les classes et les ressources avant chaque essai, y compris après un changement de branche. Dans l’éditeur, ouvrir `game/bench/EssaiSiege.tscn` dans Godot et appuyer sur F6, ou cliquer sur « Test des boss » depuis la connexion ou l’accueil en mode debug (raccourci F2). Les sept séquences défilent automatiquement. Les touches 1 à 4 sélectionnent les gardiens, 5 les attaques à distance, 6 le corps à corps et 7 le château. Un choix manuel boucle sur la séquence jusqu’à réactivation du défilement. Espace suspend ou reprend, R rejoue et Échap quitte. Le ralenti lit à un quart de la vitesse normale.
  - `siege.json` fournit des positions et des événements fictifs à `TickPlayer` et `BattleView`. Aucune partie créée, aucun score enregistré. Les séquences servent à contrôler le rendu des coups, sans reproduire la simulation du domaine. Vérifier les données avec `node --test scripts/visual-export/siege.test.mjs`.
- **Banc de perf** (`game/bench/`, bouton « Banc de perf » visible si `war_seasons/debug/show_fps`, ou `-- --bench` / `?bench`) : rejoue hors ligne la vague du banc web (`scripts/perf-bench/wave.ts`, partagé : 200 ennemis, 32 tours, graine 1, jusqu'à 129 à l'écran) avec les vraies vues du jeu. Mesure : durée des images (ce que voit le joueur), CPU du jeu (rejeu + dessin, chronométré dans `BattleView`), CPU et GPU de rendu. Résultat à l'écran, dans la console (`BENCH {...}`) et dans `user://bench_*.json`. Durée = somme des images (une mise en arrière-plan ne fausse plus le FPS) ; les sorties de l'appli pendant la mesure sont comptées (`interruptions`) : une mesure valable en a 0.
- **Tester l'export web sur un téléphone** : Godot web exige un contexte sécurisé (HTTPS ou `localhost`), une IP locale en HTTP est refusée. Servir `build/web` (`python3 -m http.server 8060 -d client-godot/build/web`) et l'exposer en HTTPS par un tunnel temporaire (`cloudflared tunnel --url http://localhost:8060`), puis ouvrir `https://<tunnel>/?bench`, téléphone en paysage, sans quitter le navigateur pendant la mesure.
- Les tests actuels sont des scripts SceneTree autonomes. gdUnit4 n’est pas installé.

## 8. Jalons

- [ ] **Spike** (≤ 1 semaine) : connexion REST, une carte, replay d'une vague solo, export Android + web, mesures sur téléphone. Critères d'arrêt : ADR 0001.
  - [x] Ossature + connexion / inscription / session persistée (2026-10-09)
  - [x] Carte : disposition chargée depuis `GET /api/v1/maps/{id}`, affichée à l'échelle de l'écran, tap → nature de la case, choix parmi les 4 cartes (2026-10-09)
  - [x] Partie : création, pose de tours au tap (Archer, Mage, Catapulte), replay des vagues à 120 ms avec interpolation, tirs et morts, palier de bonus, défaite et nouvelle partie (2026-10-09)
  - [x] Visuels identiques au web : sol et décor exportés du vrai GameScene, tours (socle + arme qui vise, Mage animé), ennemis, tirs et impacts, vérifiés par comparaison d'images ; compteur FPS en jeu (`war_seasons/debug/show_fps`) (2026-10-09)
  - [x] Calques saisonniers comparés image par image au vrai GameScene (même cadrage 800 × 640, mêmes états du domaine : annonce de crue v3, crue v3, boue et brume v1) : mêmes graines pseudo-aléatoires, donc mêmes flaques, même boue, mêmes nappes ; écart de teinte de quelques unités. Seule adaptation : le web pose les flaques sous les calques de route et de parcelles, le sol exporté est d'une pièce, d'où des flaques atténuées (`PUDDLE_VEIL`) pour le même rendu (2026-10-10)
  - [x] Exports Android + web configurés, banc de perf identique au banc web (2026-10-09)
  - [x] Barre de construction depuis le catalogue serveur (Mur, Baliste, coûts, déblocages) ; fiche de la tour touchée : stats → niveau suivant, amélioration, priorité de tir (2026-10-10)
  - [x] STOMP : `StompClient` (WebSocketPeer, STOMP 1.2) + écran coop (lobby, partie live, pose, bonus), testés contre un serveur STOMP simulé (2026-10-10)
  - [x] Versus : lobby (duel), plateau, barre d'envoi (catalogue serveur, grisée sans or), revenu et tués, aperçu de la grille adverse, victoire / défaite, retour au lobby ; reprise séparée de la coop ; testé contre un serveur STOMP simulé (2026-10-10)
  - [x] STOMP contre le vrai backend (local) : partie coop Godot ↔ web dans les deux sens, lobby, démarrage, carte choisie (Nordheim) chargée, poses de tours synchronisées et or partagé (2026-10-10). Non testés : reconnexion après coupure, bonus.
  - [x] Coop complète : chat, bonus aux libellés du serveur (un choix à la fois), écran de fin (vague atteinte, aussi en rejoignant une partie déjà terminée : `wave` de l'état du match ; nouvelle partie, accueil), reconnexion après coupure, chien de garde, reprise par code après un arrêt de l'appli ; testés contre un serveur STOMP simulé (2026-10-10)
  - [ ] Mesures sur téléphone → conclusion dans l'ADR 0001

### Mesures du banc (même vague : 200 ennemis, 32 tours, graine 1)

| Date | Client | Machine | Images (moy / p95) | FPS moy | CPU jeu moy | CPU rendu moy | Remarque |
|---|---|---|---|---|---|---|---|
| 2026-10-09 | Web (Phaser), `perf-bench` | conteneur sans GPU (SwiftShader) | — | — | 1,97 ms (`game.step`, jeu + soumission du rendu) | inclus | référence |
| 2026-10-09 | Godot natif | conteneur sans GPU (llvmpipe) | 34 / — ms | 29 | 2,88 ms (p95 6,2) | 2,55 ms | GPU émulé 22,9 ms : non représentatif |
| 2026-10-09 | Godot web (wasm) | conteneur sans GPU (SwiftShader) | — | 7 | ≈ 3,9 ms (`BattleView`) | — | rendu logiciel du navigateur : non représentatif |
| 2026-10-09 | Godot web (wasm) | iPhone de Kim, Safari (modèle à préciser) | 16,7 / 16,7 ms (p99 16,7, max 25,3) | 60,0 | 2,43 ms (p95 4,00) | 1,52 ms | 8035 images, 7 > 16,7 ms, 0 > 33 ms, 0 interruption, 129 ennemis max ; GPU non mesurable en WebGL |
| à faire | Godot Android | Android milieu de gamme (à emprunter : Kim a un iPhone) | | | | | **critère ADR : ≥ 60 FPS** |
| à faire | Godot iOS natif | iPhone de Kim | | | | | facultatif pour le spike (Xcode + compte Apple) |

Lecture : sur CPU, Godot consomme ≈ 2,7× plus que Phaser sur cette scène (≈ 5,4 ms contre 1,97 ms), tout en restant loin du budget de 16,7 ms. Si le téléphone ne tient pas 60 FPS, piste connue : passer `BattleView` du dessin immédiat en GDScript à des nœuds `Sprite2D` triés par le moteur (y-sort en C++).
- [ ] Prérequis backend (§5).
- [x] Saisons dans Godot (solo, coop, versus) : état de chaque tick (`terrain` des ticks et des snapshots), annonce de la vague suivante entre deux vagues (`GET /games/{id}/waves/next`), précisions « berge inondable » et « brume : −1 portée » sur les cases et la fiche de tour.
- [x] HUD du solo, comme le web : or, PV du château en direct pendant la vague, vague, aperçu de la suivante (`GET /games/{id}/waves/next` : types, nouveautés cerclées d'or, Boss), bouton « Lancer la vague N » / « Choisis un bonus », bilan de vague (or gagné, PV perdus), classement, recommencer avec confirmation. Disposition grand écran conforme au web.
- [ ] HUD du solo en portrait et en paysage compact.
- [x] Son, comme le web : musique de menu et de partie, bruitages des tirs, impacts, morts (hauteur selon le gabarit), destructions de tours, pose, erreur, lancement de vague, victoire, défaite ; mêmes intervalles anti-rafale ; menu « Son » (couper, Musique de fond, Bruitages) à l'accueil, en solo et en multijoueur. Coupé dans le banc de perf.
- [x] Tutoriel contextuel du solo (construction, ennemis, astuces, réglages par compte).
- [x] Coop complète (chat, fin de partie, reconnexion en cours de vague).
- [x] Versus (STOMP) : envois depuis `GET /api/v1/versus/sends`, revenu, aperçu de la grille adverse, victoire / défaite ; écrans coop et versus sur un socle commun (`MatchScreen`).
- [ ] Bascule sur ordinateur : `/jouer/` sert l'export web Godot (ADR 0004).
- [ ] Bascule sur téléphone, puis suppression du code de jeu de `frontend-web`.
- [ ] Distribution : APK, puis stores.

## 9. Questions ouvertes

- Résolution de base et mode d'étirement (§6).
- Sur le web : connexion dans Godot, ou passage du JWT depuis Next.js vers l'export web ?
- Distribution iOS : oui / non, et quand.
