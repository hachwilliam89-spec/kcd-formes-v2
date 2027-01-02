# War Seasons

![Accueil de War Seasons sous Godot, un château flottant au-dessus des quatre duchés](docs/images/accueil-godot.webp)

[![Tests et déploiement](https://github.com/hachwilliam89-spec/kcd-formes-v2/actions/workflows/deploy.yml/badge.svg?branch=main)](https://github.com/hachwilliam89-spec/kcd-formes-v2/actions/workflows/deploy.yml)

Tower defense en ligne, médiéval-fantasy : seul face à des vagues sans fin, à deux en coopération, ou l'un contre l'autre en temps réel.

[**Jouer à War Seasons**](https://kcd-formes.fr) · [Bande-annonce](https://kcd-formes.fr/bande-annonce) · [V3 sous Godot sur ordinateur](https://kcd-formes.fr/?version=godot) · [V2 classique sous Phaser](https://kcd-formes.fr/?version=phaser)

Le site ouvre Godot sur ordinateur et conserve Phaser sur téléphone, tablette ou navigateur sans WebGL 2. Les deux clients partagent les mêmes règles et le même serveur.

## Le jeu

- **Quatre cartes, quatre saisons**, avec leurs propres mécaniques : crues et grêle au printemps, boue et brume en automne…
- **Trois modes** : survie solo avec classement, coop sur un château commun, versus où l'on envoie des ennemis chez l'adversaire.
- **Cinq constructions et sept ennemis**, dont un sapeur qui quitte la route pour détruire les tours et un chevalier que seule la magie blesse.

![Choix d’Akagane, duché de l’Automne écarlate, sur le plateau en 3D, avec le palais, les cascades et le Seigneur écarlate](docs/images/choix-duches.webp)
*Avant la bataille, le choix du duché révèle le terrain, la difficulté et le gardien de la région.*

![Début de la première vague à Solkar, avec les gobelins qui sortent du vortex](docs/images/partie-solo.webp)
*Survie solo à Solkar, duché de l’Été ardent. Les premières tours défendent le coude de la route.*

![Partie versus à Nordheim : le plateau du joueur, celui de l'adversaire en miniature et le chat](docs/images/partie-versus.webp)
*Versus à Nordheim, duché de l’Hiver éternel : l'adversaire est suivi en direct à gauche, et la barre du bas sert à lui envoyer des ennemis.*

## Pourquoi une V3 ?

La V1, KCD Formes, utilisait la géométrie pour définir les caractéristiques des unités. Avec la V2, les règles de War Seasons ont rejoint un domaine Java indépendant du rendu. La V3 exploite cette séparation pour donner du relief aux duchés et animer les combats sous Godot sans réécrire la simulation.

La coopération en donne un exemple concret. Quand un joueur pose une tour, le serveur valide la case et le coût. Son allié voit la même tour et le même solde d’or, même si l’un utilise Godot et l’autre Phaser. [L’essai croisé](docs/adr/0001-client-de-jeu-godot.md#résultat-du-spike) a vérifié la création et la connexion dans les deux sens.

## Comment ça marche

Le serveur calcule toute la partie. Les clients affichent l'état reçu et envoient des intentions, qu'il valide : aucun client ne peut s'inventer de l'or ou poser une tour au mauvais endroit.

```mermaid
flowchart LR
    godot["Jeu sur ordinateur<br/>Godot, export web"]
    web["Site et jeu sur téléphone et tablette<br/>Next.js, Phaser"]
    subgraph serveur["Backend Spring Boot"]
        infra["Infrastructure<br/>REST, STOMP, JPA"]
        app["Application<br/>cas d'usage"]
        domaine["Domaine<br/>règles du jeu, Java pur"]
        infra --> app --> domaine
    end
    db[("PostgreSQL")]
    godot -->|"REST et WebSocket"| infra
    web -->|"REST et WebSocket"| infra
    infra --> db
```

| | Technologies |
|---|---|
| Backend | Java 21, Spring Boot 4, PostgreSQL 16, Flyway, STOMP sur WebSocket, JWT |
| Jeu sur ordinateur | Godot 4, GDScript typé, exporté pour le navigateur |
| Site et jeu sur téléphone et tablette | Next.js 16, React 19, Phaser 4, TypeScript, Zustand, Tailwind |
| Production | Docker Compose, Traefik, GitHub Actions, VPS |

## Ce qui vaut le détour dans le code

- **Un domaine sans framework.** Les règles sont en Java pur ; Spring, JPA et HTTP restent autour. [Des tests ArchUnit](backend/src/test/java/com/kcdformes/architecture/HexagonalArchitectureTest.java) font échouer le build si une frontière est franchie.
- **Deux façons de simuler.** En solo, une vague est [calculée d'un coup](backend/src/main/java/com/kcdformes/domain/service/WaveSimulationService.java), puis rejouée par le client. En multijoueur, [un moteur](backend/src/main/java/com/kcdformes/domain/service/MatchEngine.java) avance chaque match toutes les 120 ms et diffuse l'état à chaque tick.
- **Des vagues variées mais reproductibles.** Chaque partie a sa graine aléatoire. Les vagues sont [assemblées par composition](backend/src/main/java/com/kcdformes/domain/service/WaveFactory.java) (pattern Composite).
- **Un équilibrage mesuré.** [Un bot joue des parties complètes](backend/src/test/java/com/kcdformes/balance/BalanceHarnessTest.java) avec plusieurs stratégies et compare les résultats, au lieu de régler les valeurs au ressenti.
- **Un moteur de jeu changé, un serveur gardé.** Le jeu sur ordinateur est passé de Phaser à Godot sans réécrire les règles de combat : le domaine expose les cartes, les coûts et les règles de pose par l'API, au lieu de les laisser recopier dans chaque client. Phaser reste sur téléphone et tablette le temps d'y adapter Godot ([ADR 0001](docs/adr/0001-client-de-jeu-godot.md), [ADR 0004](docs/adr/0004-godot-ordinateur-phaser-telephone.md)).
- **Du pixel art en 2.5D dans le navigateur.** Les personnages se dressent sur un [relief en 3D](client-godot/game/hd2d/ReliefHd.gd), avec ombres et météo ([ADR 0003](docs/adr/0003-rendu-2d-hd.md)).

## Tests et qualité

- **Tests unitaires** du domaine et des cas d'usage, sans Spring ni base.
- **Tests d'intégration** sur un vrai PostgreSQL : migrations, partie solo par l'API, match coop par de vraies connexions WebSocket.
- **Tests du client Godot** : commandes, interface, pointage sur le relief, reprise après une coupure. La CI exporte ensuite le jeu et l'ouvre dans Chrome.
- **Tests du front** (Vitest) : session, partie solo, connexion temps réel de la coop et du versus, catalogue et cartes.
- **Couverture** : le build du backend échoue sous 80 % de lignes.
- **CI** : tests, lint, vérification des types et build ; analyse de sécurité CodeQL.

## Lancer le projet

Prérequis : Docker et Node.js 26.

```bash
cp .env.example .env
docker compose up -d        # PostgreSQL et backend, sur http://localhost:8080

cd frontend-web
npm ci
npm run dev                 # site et jeu Phaser, sur http://localhost:3100
```

Pour le jeu Godot, avec Godot 4.7, Google Chrome et le backend lancé, depuis la racine :

```bash
(cd frontend-web && npm run build)        # polices de l'interface
(cd scripts/visual-export && npm ci)
./scripts/sync-godot-assets.sh            # planches, sons et décors
godot --headless --path client-godot --import
godot --path client-godot
```

La documentation de l'API est alors sur [localhost:8080/swagger-ui.html](http://localhost:8080/swagger-ui.html).

Seules les musiques, privées, ne sont pas dans le dépôt.

```bash
(cd backend && ./mvnw test)              # tests unitaires et d'architecture (Java 21)
(cd frontend-web && npm ci && npm test)   # tests du front (Node 26)
```

Les tests d'intégration demandent une base dédiée : voir [AGENTS.md](AGENTS.md#commandes). Ceux du client Godot sont décrits dans [CLIENT_GODOT.md](docs/CLIENT_GODOT.md#7-tests-ci-distribution).

## Documentation

| Document | Contenu |
|---|---|
| [Architecture du backend](docs/BACKEND_ARCHITECTURE.md) | les couches, les choix et leurs raisons |
| [Game design](docs/GAME_DESIGN.md) | règles, ennemis, équilibrage |
| [Multijoueur](docs/MULTIPLAYER.md) | boucle temps réel, protocole, limites connues |
| [Cartes saisonnières](docs/SEASONAL_MAPS.md) | tracés et mécaniques des quatre cartes |
| [Client Godot](docs/CLIENT_GODOT.md) | architecture, rendu, tests et export |
| [Décisions](docs/adr) | les choix structurants (ADR) |
| [Déploiement](DEPLOY.md) | mise en production |

Projet personnel, développé en français, code et commits compris.
