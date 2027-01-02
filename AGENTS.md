# War Seasons (ex-KCD Formes v2) — cap du projet

> Fichier lu automatiquement par Codex (`AGENTS.md`) et par Claude Code (`CLAUDE.md` → `@AGENTS.md`).
> Toute décision structurante est actée ici ou dans `docs/adr/`. **Ne pas dévier de ce cap sans un nouvel ADR validé par Kim.**
> En cas de conflit entre une demande ponctuelle et ce fichier, signaler le conflit avant d'agir.

## Langue et conventions

- Code, commentaires, commits et docs en **français**.
- Commits : `type(portée): description` — types utilisés : `feat`, `fix`, `balance`, `refactor`, `test`, `docs`, `chore`.
- **GitHub**. Pour les PR, les branches distantes et la CI, utiliser directement la CLI `gh` et Git. Le connecteur a déjà renvoyé une liste vide à tort et un refus HTTP 403 lors de la création d’une PR. Avant une écriture, confirmer le compte actif avec `gh auth status --hostname github.com` et le dépôt avec `gh repo view --json nameWithOwner,viewerPermission`. Ne jamais afficher de jeton. Après une erreur, vérifier l’état distant avant de réessayer pour éviter les doublons.
- Merges Git **uniquement en terminal**, jamais via l'interface web GitHub (pertes de fichiers constatées).
- **`main` = production** : chaque push sur `main` qui touche la prod (`backend/`, `frontend-web/`, `client-godot/`, `docker/`, Compose de prod, `deploy.yml`, `godot-ci.yml` et les scripts de l'export web) déploie automatiquement sur le serveur, une fois les tests repassés. On n'y travaille jamais directement.
- **Une branche par étape**, créée depuis `main`, préfixe `feature/` (ou `fix/`, `docs/`) : ex. `feature/maps-endpoint`, `feature/godot-map-render`, `feature/godot-wave-replay`. Push de la branche pour la sauvegarder.
- Étape terminée et tests verts → merge **en terminal** avec `git merge --no-ff` (le commit de merge garde l'étape lisible dans l'historique), puis push de `main`.
- Projet **personnel** : le code est poussé sur **GitHub uniquement** (pas sur le GitLab UHA, réservé aux projets d'école).

## Le projet

Tower defense médiéval-fantasy, quatre cartes saisonnières. Solo en survie infinie, coop et versus en temps réel.

| Dossier | Rôle | Stack |
|---|---|---|
| `backend/` | Serveur de jeu autoritaire + API REST + STOMP | Java 21, Spring Boot 4, PostgreSQL 16, Flyway, Maven |
| `frontend-web/` | Client actuel (site + jeu Phaser). Devient **site vitrine** à terme | Next.js 16, React 19, Phaser 4, Tailwind, Zustand |
| `client-godot/` | **Client de jeu cible** : Android, iOS, web, desktop (à créer) | Godot 4, GDScript typé |
| `docs/` | Conception : `GAME_DESIGN`, `MULTIPLAYER`, `BACKEND_ARCHITECTURE`, `SEASONAL_MAPS`, `MAP_ASSETS`, `CLIENT_GODOT`, `adr/` | — |

## Principes non négociables

1. **Serveur autoritaire.** Toute la simulation tourne côté backend. Un client affiche l'état reçu et envoie des intentions ; il ne calcule jamais une règle de jeu.
2. **Architecture hexagonale.** Domaine pur (JDK seul, beans déclarés dans `DomainConfig`). Toute règle passe par `domain/`, jamais par un contrôleur, un mapper ou un client. La couche `application/` ne connaît que le domaine et ses ports : ni JPA, ni web. Les adapters vivent dans `infrastructure/`. `HexagonalArchitectureTest` (ArchUnit) vérifie ces frontières : on corrige le code, on n'assouplit pas la règle.
3. **Aucune règle dupliquée côté client.** Si un client a besoin d'une règle (cases constructibles, verdict de pose, coûts…), le backend l'expose via l'API. Cartes, tours, mécaniques saisonnières et envois du versus viennent de l'API côté web (`frontend-web/store/catalogStore.ts`) ; le client ne garde que la présentation (libellés, visuels). Toute nouvelle règle dont un client a besoin suit le même chemin.
4. **Un seul client de jeu à terme : Godot.** Pas de second moteur de rendu (ni React Native/Skia, ni réécriture parallèle).
5. **Réutilisation avant duplication** (voir `docs/GAME_DESIGN.md` §7).
6. **Design patterns seulement quand la complexité le justifie**, jamais par principe.

## Décisions actées

| ADR | Décision | Statut |
|---|---|---|
| [0001](docs/adr/0001-client-de-jeu-godot.md) | Client de jeu unique Godot 4 (GDScript) pour mobile + web ; Next.js gardé comme site vitrine | Accepté, sous réserve du spike |
| [0002](docs/adr/0002-proxy-mutualise-traefik.md) | Proxy HTTP(S) mutualisé du VPS (Traefik, dépôt `vps-edge`) ; KCD déclare ses routes par labels | Accepté |
| [0003](docs/adr/0003-rendu-2d-hd.md) | Pixel art en 2.5D pour les combats, décor en relief, sprites debout et rendu Compatibility conservé | Accepté, sous réserve de la fluidité en export web |
| [0004](docs/adr/0004-godot-ordinateur-phaser-telephone.md) | Pendant la transition : Godot sous `/jouer/` sur ordinateur, Phaser sur téléphone, retour à Phaser par le workflow « Version du jeu » | Accepté |

Nouvelle décision structurante → nouvel ADR `docs/adr/NNNN-titre.md` (même format) + ligne dans ce tableau.

## Transition Phaser → Godot

- **Seule référence visuelle et sonore pour l’existant : les sources locales de `frontend-web/`.** Reprendre les composants, styles, polices, sprites, sons, textes et règles d’interface du web. Le contenu Godot historique est obsolète et ne sert pas de référence. Suivre WarMap, KingdomMenu, BattleHud, GameScene et BattleFx. Ne pas réintroduire les anciens packs.
- **Avant de modifier une interface**, relever les sources web du mode, les états et les dispositions à chaque seuil CSS, y compris les règles qui en remplacent d’autres en fin de fichier. Pour le HUD, partir de `frontend-web/app/{game,coop,versus}/page.tsx`, `frontend-web/components/game/BattleHud.tsx` et `frontend-web/app/battle.css`. Une capture du solo ne définit pas la coop ou le versus.
- **Remplacer l’interface antérieure à décembre 2026 dans le parcours traité.** Conserver le socle technique et les portages de décembre conformes au web. Ne pas greffer des commandes sur l’ancien HUD ni le garder comme repli sur un autre format.
- **Avant la PR**, tester la disposition effective et comparer les captures locales aux références du même mode en portrait, paysage compact, paysage très large et court, et grand écran. Consigner les dimensions, écarts et formats non vérifiés. Ne pas annoncer la parité sur la seule base de tests fonctionnels. Pour le multijoueur, exécuter `node scripts/visual-export/verifier-hud.mjs` puis la suite Godot. Les deux vérifient la même grille de référence, voir `docs/CLIENT_GODOT.md` §4.
- Godot, l’éditeur, les tests headless, un aperçu sur la boucle locale et les captures du jeu sont autorisés pour vérifier le travail. Ne pas inspecter le jeu en production. Voir la validation autonome ci-dessous.
- Limiter chaque changement aux fichiers nécessaires à l’étape. Pour les décors, conserver les exports du `GameScene` web. Les paramètres des tours, ennemis et tirs proviennent également du web.

- Tant que le spike Godot n'est pas validé : `frontend-web` évolue normalement.
- **Dès le spike validé** : `frontend-web/components/game/GameScene.ts` est en gel fonctionnel — corrections de bugs uniquement, toute nouvelle feature visuelle va dans `client-godot/`.
- Les changements de gameplay se font dans le backend : ils profitent aux deux clients pendant la transition.
- Pendant la transition, les ordinateurs jouent à l'export web Godot sous `/jouer/` et les téléphones à Phaser (ADR 0004). Le code de jeu de Next est supprimé quand Godot couvre aussi les téléphones.
- Règles du client Godot : voir `docs/CLIENT_GODOT.md` (à respecter dès le premier commit).

## Godot, Codex et Claude Code

- Les deux assistants suivent ce fichier. Le MCP local `godot` est facultatif. Avant une opération, vérifier avec `get_project_info` le projet, la scène ouverte, les changements non enregistrés et les tâches en cours. Un seul assistant modifie une scène à la fois. Ne jamais écraser une édition en cours, arrêter une session de Kim ou enregistrer une scène sans rapport avec la tâche. Relire le diff après sauvegarde.
- Utiliser le MCP pour inspecter les nœuds, les propriétés et le journal, reproduire un défaut ou capturer le jeu. Si l’éditeur est fermé, les tests en ligne de commande restent disponibles. N’ouvrir qu’une instance par répertoire de projet. Ne jamais exposer le serveur au réseau, publier son jeton, enregistrer les chemins privés dans Git ou exporter le plugin.
- Les essais utilisent des données fictives ou des comptes dédiés. Vérifier la destination effective, y compris `override.cfg`, avant tout appel réseau. Aucune action sur une partie, un classement, une sauvegarde ou une session réelle de Kim. Les captures restent locales, cadrées sur le jeu, sans données personnelles.

## Architecture du client

- Respecter les frontières de `docs/CLIENT_GODOT.md` §3. HTTP et STOMP passent par les adaptateurs réseau. Les DTO traduisent les messages. Les contrôleurs coordonnent les intentions, les réponses et les états d’attente. Les vues reçoivent des données et émettent des signaux. Aucun appel réseau dans un composant graphique.
- Une animation suit les ticks ou les snapshots. Aucune fin de tween, fréquence d’affichage ou collision visuelle ne décide des dégâts, du coût, de la victoire ou de la progression. Réutiliser le rendu commun au solo, à la coop et au versus. Garder les différences de transport hors des vues.
- Extraire un composant cohérent avant d’alourdir un écran central. Préférer les ressources du catalogue, le thème partagé et la conversion de grille existante. Pas de nouvel autoload pour partager un état propre à une scène. À chaque revue, vérifier les dépendances introduites et les chemins d’erreur, déconnexion, reprise et destruction de scène concernés.

## Refonte graphique

- Distinguer le portage fidèle de l’existant et la refonte explicitement demandée. Pour le portage, conserver la référence web locale. Pour la refonte, définir une direction originale de fantasy médiévale en pixel art avec profondeur, éclairage et effets atmosphériques. Les jeux cités servent de repères de qualité. Ne reproduire aucun personnage, décor, sprite ou morceau protégé.
- Avant de généraliser un nouveau style, réaliser une scène témoin à l’échelle de jeu avec décor, personnage, tour, ennemi, impact et interface. Comparer les images locales et faire valider par Kim uniquement le choix artistique initial ou un changement de direction. Documenter ensuite palette, échelle, pivots, lumière, silhouettes et rythme des animations retenus.
- Garder les quatre saisons reconnaissables. Préserver la lecture des voies, cases, cibles, portées, PV et commandes même pendant un siège. Distinguer les états par forme ou mouvement en plus de la couleur. Contrôler les superpositions, le contraste, les bords du cadre et la lisibilité tactile.
- Vérifier anticipation, contact synchronisé au tick, récupération, transitions, pause et reprise. Comparer le même scénario avant et après sur une vague dense. Mesurer temps d’image et fluidité sur la cible disponible. Viser 60 images/s selon l’ADR 0001 et signaler toute régression ou plateforme non mesurée. Un changement de moteur, de projection ou de chaîne de rendu structurante exige un ADR validé.

## Validation autonome

- Reproduire d’abord le problème, écrire un test de régression et constater l’échec. Après correction, relancer le cas ciblé puis les suites concernées. Pour Godot, exécuter `node scripts/tester-godot.mjs` depuis la racine et `node --test scripts/*.test.mjs scripts/visual-export/*.test.mjs` (sur un clone neuf, d’abord `./scripts/preparer-tests-godot.sh`). Inspecter les erreurs moteur même avec un code de sortie nul. La CI lance ces deux suites sans affichage : elle ne valide pas les pixels.
- Pour toute évolution visuelle, inspecter soi-même le rendu réel sur une scène locale représentative, en paysage compact et large. Contrôler les états pertinents, les interactions clavier, souris, manette ou tactiles et les images clés de l’animation. Comparer à la référence à cadrage égal. Une exécution sans affichage ne valide pas les pixels.
- Pour une sauvegarde, vérifier une fermeture complète et une nouvelle session isolée. Pour le multijoueur, vérifier deux clients de test, la coupure et la reconnexion sur un backend local. Pour un contrat modifié, vérifier aussi les tests du serveur et des autres clients touchés.
- Corriger et retester sans demander à Kim de répéter les scénarios courants. Rapporter les tests réellement exécutés, les résultats, les limites et les preuves utiles. Solliciter Kim seulement pour un arbitrage artistique ou produit, une décision structurante, une autorisation requise ou un appareil ou accès indispensable indisponible. Dans ce cas, donner un scénario court et le résultat attendu.

## Lisibilité

Le code est écrit pour être relu par quelqu'un qui découvre le module.

- Noms complets et explicites ; une fonction fait une chose et son nom le dit.
- Retours anticipés plutôt que des `if` imbriqués ; pas de ternaire imbriqué ni d'astuce dense.
- Les commentaires expliquent le **pourquoi** (règle de jeu, choix d'équilibrage, piège évité), jamais le quoi. Pas de code commenté ni de code mort.
- Une abstraction, une dépendance ou un outil répond à un besoin déjà rencontré.

## Tests

- **Cycle rouge → vert → nettoyage** pour tout nouveau comportement et tout bug : écrire le test, le voir échouer pour la bonne raison, corriger, relire.
- Tester des comportements (JUnit 5 + AssertJ, `@DisplayName` en français), pas l'implémentation. Domaine et use cases se testent sans Spring, avec les doublures en mémoire de `src/test/java/com/kcdformes/testing/`.
- Une règle qui dépend de la base, de HTTP ou de STOMP a aussi un test d'intégration `*IT`, sur un vrai PostgreSQL, sans mock.
- Front web : Vitest et Testing Library, fichier `*.test.ts(x)` à côté du code testé, doublures dans `frontend-web/testing/`. Pas de test du rendu Phaser (`GameScene.ts`), ni de dépendance aux musiques privées.
- Tout endpoint qui touche une partie a un test d'accès par un autre joueur.
- Un changement d'équilibrage se mesure avec `BalanceHarnessTest`, avant et après.
- Couverture : 80 % des lignes au minimum, vérifiée par le build. Le nombre d'avertissements ESLint accepté par la CI ne peut que baisser.
- Ne jamais désactiver, sauter ou affaiblir un test, un seuil ou une règle pour faire passer la CI.

## Ne jamais

- Commiter un secret, un `.env` ou un asset sous licence (sprites CraftPix). Les musiques, générées par Kim, restent elles aussi hors du dépôt.
- Modifier une migration Flyway déjà sur `main` : on en crée une nouvelle.
- Merger sur `main` avant que la CI de la branche soit verte : `deploy.yml` refuserait de déployer, et `main` resterait cassée.
- Élargir une tâche sans le signaler.

## Façon de travailler

- Garder une conversation par module. Après le merge d’une étape, ouvrir un nouveau fil pour le module suivant et indiquer les chemins exacts dans la demande.
- Garder la vitesse Standard. Lorsque le choix du modèle est disponible, utiliser Astra pour la logique et l’architecture, Sol pour le portage visuel et le mode Instantané pour la rédaction narrative.
- Expliquer le **pourquoi** des choix, pas seulement le comment.
- Si tu ne peux pas lancer les tests toi-même, donne les commandes exactes à exécuter.
- Mettre à jour la doc concernée (GAME_DESIGN, MULTIPLAYER, CLIENT_GODOT, ADR) **dans le même commit** que le changement qui la rendrait fausse.

## Commandes

```bash
# Backend : tests unitaires et d'architecture
cd backend && ./mvnw test

# Backend : comme la CI (tests d'intégration et couverture en plus).
# Une fois : docker compose up -d postgres
#            docker compose exec postgres createdb -U kcd_user kcdformes_test
SPRING_DATASOURCE_USERNAME=kcd_user SPRING_DATASOURCE_PASSWORD=changeme \
  ./mvnw verify -Pintegration

# Front web : comme la CI
cd frontend-web && npm ci && npm run lint -- --max-warnings 13 && npx tsc --noEmit && npm test && npm run build

# Stack locale complète
docker compose up -d
```

```bash
# Client Godot : visuels et sons du web (planches du web, sons et décor exporté, hors git), import (obligatoire après un clone), lancement
./scripts/sync-godot-assets.sh
godot --headless --path client-godot --import
godot --path client-godot
```

Tests Godot et exports : voir `docs/CLIENT_GODOT.md` §7.
