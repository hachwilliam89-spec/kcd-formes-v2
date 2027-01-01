# War Seasons

![War Seasons : quatre saisons, un château à défendre](frontend-web/app/opengraph-image.jpg)

[![Tests et déploiement](https://github.com/hachwilliam89-spec/kcd-formes-v2/actions/workflows/deploy.yml/badge.svg?branch=main)](https://github.com/hachwilliam89-spec/kcd-formes-v2/actions/workflows/deploy.yml)

Tower defense en ligne, médiéval-fantasy : seul face à des vagues sans fin, à deux en coopération, ou l'un contre l'autre en temps réel.

**Jouer : [kcd-formes.fr](https://kcd-formes.fr)**

## Le jeu

- **Quatre cartes, quatre saisons**, avec leurs propres mécaniques : crues et grêle au printemps, boue et brume en automne…
- **Trois modes** : survie solo avec classement, coop sur un château commun, versus où l'on envoie des ennemis chez l'adversaire.
- **Cinq constructions et sept ennemis**, dont un sapeur qui quitte la route pour détruire les tours et un chevalier que seule la magie blesse.

![Partie solo sur la carte du printemps : des tours tirent sur les ennemis qui encerclent le château](docs/images/partie-solo.webp)
*Solo, au printemps : la pluie est tombée et les ennemis arrivent des deux côtés.*

![Partie versus sur la carte d'hiver : le plateau du joueur, celui de l'adversaire en miniature et le chat](docs/images/partie-versus.webp)
*Versus, en hiver : l'adversaire est suivi en direct à gauche, et la barre du bas sert à lui envoyer des ennemis.*

## Comment ça marche

Le serveur calcule toute la partie. Les clients affichent l'état reçu et envoient des intentions, qu'il valide : aucun client ne peut s'inventer de l'or ou poser une tour au mauvais endroit.

```mermaid
flowchart LR
    web["Client web<br/>Next.js, Phaser"]
    godot["Client Godot<br/>mobile et web, en cours"]
    subgraph serveur["Backend Spring Boot"]
        infra["Infrastructure<br/>REST, STOMP, JPA"]
        app["Application<br/>cas d'usage"]
        domaine["Domaine<br/>règles du jeu, Java pur"]
        infra --> app --> domaine
    end
    db[("PostgreSQL")]
    web -->|"REST et WebSocket"| infra
    godot -->|"REST et WebSocket"| infra
    infra --> db
```

| | Technologies |
|---|---|
| Backend | Java 21, Spring Boot 4, PostgreSQL 16, Flyway, STOMP sur WebSocket, JWT |
| Client web | Next.js 16, React 19, Phaser 4, TypeScript, Zustand, Tailwind |
| Client web sur ordinateur (bascule préparée) et mobile, en cours | Godot 4, GDScript typé |
| Production | Docker Compose, Traefik, GitHub Actions, VPS |

## Ce qui vaut le détour dans le code

- **Un domaine sans framework.** Les règles sont en Java pur ; Spring, JPA et HTTP restent autour. [Des tests ArchUnit](backend/src/test/java/com/kcdformes/architecture/HexagonalArchitectureTest.java) font échouer le build si une frontière est franchie.
- **Deux façons de simuler.** En solo, une vague est [calculée d'un coup](backend/src/main/java/com/kcdformes/domain/service/WaveSimulationService.java), puis rejouée par le client. En multijoueur, [un moteur](backend/src/main/java/com/kcdformes/domain/service/MatchEngine.java) avance chaque match toutes les 120 ms et diffuse l'état à chaque tick.
- **Des vagues variées mais reproductibles.** Chaque partie a sa graine aléatoire. Les vagues sont [assemblées par composition](backend/src/main/java/com/kcdformes/domain/service/WaveFactory.java) (pattern Composite).
- **Un équilibrage mesuré.** [Un bot joue des parties complètes](backend/src/test/java/com/kcdformes/balance/BalanceHarnessTest.java) avec plusieurs stratégies et compare les résultats, au lieu de régler les valeurs au ressenti.
- **Deux clients, un seul serveur.** Un client Godot a été ajouté à côté du client Phaser pour couvrir le mobile, sans réécrire les règles de combat. Le domaine expose les cartes, les coûts et les règles de pose par l'API, au lieu de les laisser recopier dans chaque client. Le choix est expliqué dans l'[ADR 0001](docs/adr/0001-client-de-jeu-godot.md).

## Tests et qualité

- **Tests unitaires** du domaine et des cas d'usage, sans Spring ni base.
- **Tests d'intégration** sur un vrai PostgreSQL : migrations, partie solo par l'API, match coop par de vraies connexions WebSocket.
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
npm run dev                 # http://localhost:3100
```

La documentation de l'API est alors sur [localhost:8080/swagger-ui.html](http://localhost:8080/swagger-ui.html).

Les planches graphiques du web sont versionnées. Seules les musiques privées nécessitent un transfert séparé.

```bash
(cd backend && ./mvnw test)              # tests unitaires et d'architecture (Java 21)
(cd frontend-web && npm ci && npm test)   # tests du front (Node 26)
```

Les tests d'intégration demandent une base dédiée : voir les commandes dans [AGENTS.md](AGENTS.md#commandes).

## Documentation

| Document | Contenu |
|---|---|
| [Architecture du backend](docs/BACKEND_ARCHITECTURE.md) | les couches, les choix et leurs raisons |
| [Game design](docs/GAME_DESIGN.md) | règles, ennemis, équilibrage |
| [Multijoueur](docs/MULTIPLAYER.md) | boucle temps réel, protocole, limites connues |
| [Cartes saisonnières](docs/SEASONAL_MAPS.md) | tracés et mécaniques des quatre cartes |
| [Client Godot](docs/CLIENT_GODOT.md) | architecture et avancement |
| [Décisions](docs/adr) | les choix structurants (ADR) |
| [Déploiement](DEPLOY.md) | mise en production |

Projet personnel, développé en français, code et commits compris.
