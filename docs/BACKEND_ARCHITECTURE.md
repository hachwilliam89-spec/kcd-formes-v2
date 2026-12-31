# War Seasons — Comprendre le backend (guide néophyte)

> Objectif de ce document : expliquer comment **j'ai construit** le backend, **pourquoi j'ai fait ces choix** de découpage et de patterns, et où ils se traduisent dans le code. Tous les exemples ci-dessous pointent vers de vrais fichiers du dépôt (`backend/src/main/java/com/kcdformes/...`), pas du code théorique.

Dernière mise à jour : 2026-12-27 (couche application indépendante de JPA, frontières vérifiées par ArchUnit)

## 1. Ma décision de départ : ne pas tout mettre dans les Controllers

Le réflexe le plus simple aurait été un Controller Spring qui reçoit la requête HTTP, parle directement à la base de données via JPA et renvoie la réponse — tout dans la même classe. Ça suffit pour un prototype, mais **j'ai choisi de ne pas partir là-dessus** : dès que le projet grossit, la logique de jeu (calcul des dégâts, placement des tours, génération des vagues) se mélange aux préoccupations techniques (HTTP, SQL, JSON) et devient impossible à tester sans démarrer tout le serveur.

**J'ai donc opté pour une architecture hexagonale** (« Ports & Adapters »), avec une règle que je me suis imposée : **le cœur du jeu (le domaine) ne doit rien savoir de Spring, de JPA ni du HTTP.** Tout ce qui est technique est repoussé vers l'extérieur, et le domaine ne communique avec le monde extérieur qu'à travers des interfaces qu'il définit lui-même (les « ports »).

## 2. Les trois couches du projet

J'ai organisé le code Java en trois packages racine, qui correspondent exactement aux trois couches de l'architecture hexagonale :

```
backend/src/main/java/com/kcdformes/
├── domain/            ← le cœur : les règles du jeu, aucune dépendance technique
│   ├── model/          (Tower, Castle, Enemy, Wave, GameMap, EnemyType, TowerType...)
│   ├── service/        (PathfindingService, WaveFactory, WaveSimulationService, PlaceTowerService...)
│   ├── port/in/        (interfaces "ce que le domaine sait faire" — les use cases)
│   ├── port/out/       (interfaces "ce dont le domaine a besoin" — la persistance vue du domaine)
│   └── exception/      (CellOccupiedException, InsufficientGoldException...)
│
├── application/        ← l'orchestration : fait le lien entre HTTP, domaine et base de données
│   └── usecase/        (GameService, MatchService, AuthService, LeaderboardService, catalogues)
│
└── infrastructure/     ← le monde extérieur : tout ce qui est technique
    ├── web/             (controllers REST, DTOs)
    ├── ws/              (STOMP : commandes reçues, diffusion des snapshots)
    ├── scheduler/       (MatchTicker : fait avancer les matchs en temps réel)
    ├── persistence/     (entités JPA, repositories Spring Data, mappers JSON)
    └── config/          (sécurité, JWT, Swagger, déclaration des beans du domaine)
```

La règle que je m'impose est une **dépendance à sens unique** : **`infrastructure` dépend de `application` qui dépend de `domain`, mais jamais l'inverse.** Si on ouvre n'importe quelle classe du package `domain`, elle ne doit importer ni `jakarta.persistence` (JPA), ni `org.springframework.web` (HTTP), ni `org.springframework.stereotype.Service`. Cette règle est **vérifiée par des tests** (`HexagonalArchitectureTest`, avec ArchUnit), lancés avec les tests unitaires :

- le domaine ne dépend que du JDK et de lui-même ;
- l'application n'utilise ni l'infrastructure, ni JPA, ni le web ; elle garde deux annotations Spring, `@Service` et `@Transactional` ;
- les contrôleurs REST et STOMP n'accèdent jamais directement à la persistance.

## 3. Le domaine : le cœur du jeu

### 3.1 Le modèle (`domain/model`)

Ce sont des classes Java "pures" qui représentent les concepts du jeu et contiennent leurs propres règles. Exemple avec `Tower.java` : la classe sait calculer ses propres dégâts (`getDamage()`), sa portée (`getRange()`), son coût d'amélioration (`getUpgradeCost()`) — ce n'est pas un simple "sac de champs" (DTO anémique), c'est un objet qui encapsule du comportement. **J'ai choisi un modèle "riche" (rich domain model)**, à l'opposé d'un modèle anémique où toute la logique vivrait dans des services externes : les règles restent au plus près des données qu'elles manipulent.

`TowerType` et `EnemyType` sont des enums qui regroupent les caractéristiques par type (dégâts de base, coût, PV, etc.) — une forme légère de **polymorphisme par données** : au lieu d'avoir une sous-classe Java par type de tour, chaque constante de l'enum porte ses propres valeurs, et le code se contente de lire `type.baseDamage`, `type.damageType`, etc.

### 3.2 Les services domaine (`domain/service`)

Ce sont les classes qui contiennent la logique de jeu trop complexe pour vivre dans un seul objet du modèle : `PathfindingService` (calcul de chemin), `WaveSimulationService` (simulation tick par tick d'une vague), `WaveFactory` (génération des vagues), `PlaceTowerService` / `UpgradeTowerService` (règles de placement/amélioration). Aucune de ces classes n'a d'annotation Spring (`@Service`, `@Component`) — elles sont déclarées comme beans Spring ailleurs, dans `infrastructure/config/DomainConfig.java` :

```java
@Configuration
public class DomainConfig {
    @Bean
    public WaveFactory waveFactory() { return new WaveFactory(); }
    // ...
}
```

**C'est un choix délibéré de ma part** (voir le commentaire dans le fichier) : *"Déclare les services domaine purs comme beans Spring. Ils n'ont pas `@Component` car le domaine ne dépend pas de Spring."* Résultat : le domaine reste injectable par Spring sans jamais importer Spring lui-même — je garde la contrainte que je me suis fixée en §1.

#### Prototype de combat des héros

À la création d’une partie, le champ optionnel `mode` distingue `SURVIE` et `HISTOIRE`. La Survie reste le défaut. En Histoire, le conseil accepte `difficulte` (`FACILE` ou `NORMAL` par défaut) à la création. La Survie refuse ce champ renseigné. Une partie Histoire commence à Solkar, conserve son mode en base et accepte les ordres du point d’entrée de campagne. Le lancement d’une vague de Survie y est refusé pour préserver le classement. Les clients du premier prototype peuvent encore engager la campagne par leur premier ordre de mission. La réponse d’état indique le mode enregistré.

En Histoire, `WaveSimulationService.simulerEscouade` partage une voie, une horloge et les mêmes ennemis entre les tours et les héros. Chaque membre reçoit un ordre dans `ordres`, par exemple `{"zahir":"TENIR","nayla":"DEPLOYER","idriss":"RESTER_AU_PALAIS"}`. Le serveur valide l’ensemble avant de simuler, dans l’ordre stable Zahir, Nayla, Idriss. Tenir exige une position acquise. Seuls les héros sur la route ont un `CombatHeros`. Chaque fiche transmet le seuil absolu `xpProchainGrade` du palier suivant, nul au rang Divin. Le journal plat identifie chaque entrée par le couple tick et héros. Le champ facultatif `duel` indique le type de l’adversaire engagé. Chaque ennemi ne peut provoquer qu’un duel par vague. Les morts dues aux héros ou à l’Éclipse sont créditées avant le traitement des tours, dans le même solde de vague. L’ancien parcours à recrue unique conserve ses règles de contact.

`SynergiesSolkar` vit le temps de la vague. Le serveur évalue les distances sur la voie, résout les ripostes et annonce les phases de l’Éclipse par le journal de Zahir. Les cibles sont fixées au séisme. Le journal des morts reste commun aux tours et aux héros. La reprise relit le bilan de la vague terminée, sans relancer la charge.

Le résultat associe à chaque tick de déploiement les coordonnées du héros, ses PV et, selon le tick, le début de l’attaque ou son impact. Les morts ennemies rejoignent les événements habituels de la vague. Le point d’entrée `POST /api/v1/games/{gameId}/campagne/mission` reçoit les trois ordres et le numéro de vague, vérifie le propriétaire de la partie et renvoie `vague`, `heros`, `partie`, `dialogues` et `dragon`. Le champ `vague` désigne la vague à jouer. Le format historique à un seul ordre accepte encore une omission pour la première vague. Le serveur refuse un numéro périmé avant toute simulation. Le verrou optimiste de la partie protège deux ordres concurrents. Seul l’ancien parcours qui engage une partie de Survie vierge par un ordre conserve une mission d’une vague.

V12 enregistre l’escouade et les derniers ordres en JSONB. À la reprise d’une sauvegarde V9, la recrue garde son état et ses deux compagnons commencent au palais. Le premier ordre collectif ferme l’accès au parcours individuel. L’état `escouade` expose les positions, grades, statistiques et ordres possibles calculés par le domaine. Chaque bilan enregistre ensemble la progression sur la voie, les PV, l’alternance d’esquive, l’XP, le délai de blessure, le palais et les tours. `GET /api/v1/games/solkar` ne considère que la dernière mission du joueur authentifié. Une lecture ne fait avancer aucun compteur. Le parcours historique à recrue unique conserve la victoire de survie à la vague 10. Le record de survie est indépendant de la mission.

V13 conserve `frappes_seuil` sur la partie, initialisé à zéro pour les sauvegardes antérieures. L’état `seuil` fournit la position du Dragon fixe, les points restants des deux bornes, la limite de vagues et la fermeture. Dans une vague d’escouade, `DragonSolaire` résout l’alerte, le souffle, la visée et le trait éventuels, puis la frappe sur la même horloge que les héros. Les phases `VISEE` et `TRAIT` désignent la même cible. Le bilan d’escouade applique la réparation de Zahir avant sauvegarde. Relire le bilan ne déclenche aucun soin. Le journal `dragon` porte le tick, la phase, le héros et la vue du seuil. Un rappel termine immédiatement la vague sans créditer les unités rappelées. Le domaine donne la priorité à la chute du palais, puis à la fermeture (`MISSION_ACCOMPLIE`), puis à l’expiration de la dixième vague (`DEFEAT`). La transaction conserve aussi le dernier bilan pour la reprise.

En Histoire, `WaveFactory` annonce et génère un seul `BRISEUR` à la vague 10. Les tirs de siège réutilisent `towerDamageEvents`. Chaque coup porte les PV restants de la structure (`hpAfter`) et sa trace avec les coordonnées au moment du coup. Le bilan d’escouade distingue la sommation du Briseur de celle rapportée par l’éclaireur si la brèche est fermée plus tôt.

`DialoguesSolkar` sélectionne les répliques d’après les ordres, la santé de chacun et les événements de la simulation. Une sortie sous le tiers des PV déclenche l’avertissement de la recrue. Chaque entrée de `dialogues` contient un identifiant et un tick (0 avant le combat, positif pendant, nul au bilan). V10 conserve les identifiants émis avec la partie. Une alerte de combat reste disponible si son locuteur est déjà blessé au tick concerné. V11 conserve séparément la liste ordonnée `dernierBilan`, remplacée à chaque vague validée. La reprise permet de relire ce bilan, même après une victoire ou une défaite. Les interventions en combat ne sont pas rejouées.

### 3.3 Les ports — les interfaces du domaine

Un **port** est juste une interface Java définie dans le domaine, qui décrit un contrat sans dire comment il est rempli. Il y en a deux sortes :

**Port "in"** (`domain/port/in`) : ce que le domaine *offre* au monde extérieur. Ce sont les "use cases" — une interface par action possible dans le jeu : `PlaceTowerUseCase`, `StartWaveUseCase`, `UpgradeTowerUseCase`, `GetGameStateUseCase`… Chacune définit aussi ses propres objets de commande/résultat sous forme de `record` imbriqué, par exemple :

```java
public interface PlaceTowerUseCase {
    record PlaceTowerCommand(UUID gameId, UUID playerId, TowerType towerType, int x, int y) {}
    Tower placeTower(PlaceTowerCommand command);
}
```

Ce `PlaceTowerCommand` est une petite application du **pattern Command** : on encapsule "une action à exécuter avec ses paramètres" dans un objet, plutôt que de passer cinq arguments bruts à une méthode. Ça rend les signatures stables même si les paramètres internes évoluent.

**Port "out"** (`domain/port/out`) : ce dont le domaine a *besoin* du monde extérieur, typiquement la persistance — mais vue avec le vocabulaire du domaine, pas celui de la base de données. Exemple, `GameRepository` :

```java
public interface GameRepository {
    Game create(NewGame newGame);
    Optional<Game> findById(UUID gameId);
    void save(Game game);
    Optional<GameMap> findMapByGameId(UUID gameId);
    void saveMap(UUID gameId, GameMap map);
}
```

Le domaine appelle cette interface sans savoir si, derrière, il y a PostgreSQL, un fichier, ou une base en mémoire pour les tests. C'est l'inversion de dépendance classique : c'est le domaine qui définit l'interface dont il a besoin, et c'est la couche infrastructure qui doit s'y conformer — pas l'inverse.

## 4. L'infrastructure : le monde extérieur

### 4.1 Les Adapters — relier les ports à la vraie technologie

Un **Adapter**, au sens du pattern du même nom, est une classe qui implémente un port du domaine en s'appuyant sur une technologie concrète. `GameRepositoryAdapter` (dans `infrastructure/persistence/repository`) implémente le port `GameRepository` en utilisant Spring Data JPA en coulisses :

```java
@Component
public class GameRepositoryAdapter implements GameRepository {
    private final GameJpaRepository gameJpaRepository;
    private final CastleJpaRepository castleJpaRepository;
    private final GameMapMapper gameMapMapper;
    // findById : GameEntity + CastleEntity → Game (domaine)
    // save     : Game → entités, avec verrou optimiste (@Version)
}
```

Une partie occupe deux tables (`games` et `castles`) : c'est l'adapter qui le sait, pas le domaine.

Ni le domaine ni la couche application ne voient `CastleJpaRepository` ou `GameMapMapper` : ils appellent juste `gameRepository.findById(...)`. Si demain on remplace PostgreSQL par autre chose, seul cet Adapter change — aucune ligne du domaine n'est touchée. `PlayerRepositoryAdapter` suit le même principe pour les ports `PlayerRepository` et `AccountRepository`, `MapScoreRepositoryAdapter` pour les scores par carte.

### 4.2 Le pattern Repository — la persistance brute

Sous l'Adapter, on trouve les vraies interfaces Spring Data JPA (`GameJpaRepository`, `CastleJpaRepository`, `PlayerJpaRepository`) — c'est le **pattern Repository** fourni "gratuitement" par Spring Data : on déclare juste une interface qui étend `JpaRepository<Entité, TypeId>`, et Spring génère l'implémentation (les `save`, `findById`, etc.) au démarrage, sans qu'on écrive de SQL pour les cas simples :

```java
public interface GameJpaRepository extends JpaRepository<GameEntity, UUID> {
    List<GameEntity> findAllByPlayerIdOrderByStartedAtDesc(UUID playerId);
}
```

Cette interface ne fait *pas* partie du domaine — elle vit dans `infrastructure/persistence/repository`, et seul l'Adapter (4.1) y a accès. Le domaine ne connaît que `GameRepository` (le port).

### 4.3 Entités JPA vs modèle du domaine — deux objets, pas un seul

**J'ai délibérément séparé deux représentations** pour un même concept — ce n'est pas un doublon oublié, mais un choix :

- `GameEntity`, `CastleEntity`, `PlayerEntity` (dans `infrastructure/persistence/entity`) sont des classes annotées `@Entity` / `@Column`, qui décrivent une **table SQL**. Elles n'ont aucune logique de jeu, ce sont des conteneurs de données pour Hibernate.
- `Game`, `Castle`, `Tower`, `Wave` (dans `domain/model`) sont les objets du **domaine**, avec leur logique métier, et n'ont aucune annotation JPA.

Pourquoi ne pas fusionner les deux ? Parce que ça lierait le modèle de la base de données (qui doit pouvoir évoluer pour des raisons techniques : index, normalisation...) au modèle métier (qui doit pouvoir évoluer pour des raisons de gameplay) — deux choses qui changent pour des raisons différentes ne doivent pas être la même classe.

Le cas le plus parlant est `GameMap` : son état (tours posées, dimensions, chemin) est un objet du domaine, mais il est stocké en base comme une simple colonne JSON (`CastleEntity.mapState`, typée `jsonb` côté PostgreSQL). La conversion entre les deux est un **Mapper** dédié, `GameMapMapper` :

```java
@Component
public class GameMapMapper {
    public Map<String, Object> toJson(GameMap map) { ... }   // domaine -> JSON
    public GameMap fromJson(Map<String, Object> json) { ... } // JSON -> domaine
}
```

Le code de `toJson`/`fromJson` contient d'ailleurs des commentaires sur des bugs de migration déjà rencontrés (réutiliser l'id d'une tour, gérer l'absence d'un champ `hp` sur une vieille partie) — un bon exemple de pourquoi cette conversion mérite sa propre classe testée plutôt que d'être éparpillée.

Le schéma de la base lui-même évolue par **migrations Flyway** (`backend/src/main/resources/db/migration/V1__..sql`, `V2__...`, etc.) : Hibernate est configuré en `ddl-auto: validate`, donc il ne modifie jamais le schéma automatiquement — toute évolution (ajouter une colonne, par exemple `seed` sur `games`) passe par un fichier de migration versionné.

### 4.4 Les Controllers — la porte d'entrée HTTP

**J'ai gardé les controllers volontairement fins** ("thin controllers", dans `infrastructure/web/controller`) : ils ne contiennent aucune règle de jeu, juste de la traduction HTTP <-> appel de use case. `GameController.placeTower` :

```java
@PostMapping("/{gameId}/towers")
public ResponseEntity<TowerResponse> placeTower(
        @PathVariable UUID gameId,
        @Valid @RequestBody PlaceTowerRequest request,
        Authentication auth) {
    Tower tower = gameService.placeTower(
            new PlaceTowerCommand(gameId, playerId(auth), request.towerType(), request.x(), request.y()));
    return ResponseEntity.status(HttpStatus.CREATED).body(TowerResponse.from(tower));
}
```

Trois lignes : on transforme le DTO de requête en `Command` (le port "in", voir 3.3), on appelle le service, on transforme le résultat en DTO de réponse. Toute la vraie logique (vérifier l'or, le déblocage, la géométrie) est ailleurs.

### 4.5 Les DTOs — ne jamais exposer le domaine ou les entités directement

`PlaceTowerRequest`, `CreateGameRequest`, `TowerResponse`, `GameResponse`, `WaveResponse` (dans `infrastructure/web/dto`) sont des **DTO** (Data Transfer Objects) : des `record` Java simples, dont le seul rôle est de définir la forme exacte du JSON échangé avec le frontend. **Je ne renvoie jamais** directement une entité JPA ou un objet du domaine en réponse HTTP, pour deux raisons :

1. **Découplage** : le contrat JSON de l'API peut évoluer indépendamment du modèle interne (ajouter/renommer un champ DTO sans toucher au domaine, ou inversement).
2. **Sécurité/propreté** : une entité JPA traîne des relations (`@ManyToOne`), parfois chargées paresseusement (lazy) — la sérialiser directement peut planter ou fuiter des données non voulues.

Les DTO de requête portent les annotations de validation Bean Validation (`@NotBlank`, `@Min`, `@NotNull`), vérifiées automatiquement par Spring grâce à `@Valid` dans la signature du controller, avant même d'atteindre la logique métier.

Les DTO de réponse utilisent une **méthode de fabrique statique** `from(...)` (`TowerResponse.from(tower)`, `GameResponse.from(state)`) plutôt qu'un constructeur appelé depuis le controller — un mini pattern **Factory Method** qui centralise la conversion domaine → DTO au même endroit que la définition du DTO, plutôt que de l'éparpiller dans chaque controller qui en a besoin.

### 4.6 Gestion centralisée des erreurs

`GlobalExceptionHandler`, annoté `@RestControllerAdvice`, intercepte les exceptions levées n'importe où dans le code (typiquement depuis le domaine, qui lève des exceptions métier comme `InsufficientGoldException` ou `CellOccupiedException`) et les traduit en réponse HTTP avec le bon code de statut :

```java
@ExceptionHandler(InsufficientGoldException.class)
public ResponseEntity<Map<String, String>> handleInsufficientGold(InsufficientGoldException ex) {
    return ResponseEntity.status(HttpStatus.PAYMENT_REQUIRED).body(Map.of("error", ex.getMessage()));
}
```

Avantage : le domaine se contente de lever une exception qui porte du sens métier (`InsufficientGoldException`, pas un vague `RuntimeException`), sans jamais savoir ce qu'est un code HTTP 402 — encore une fois, la couche infrastructure traduit, le domaine reste ignorant de la technique.

### 4.7 Sécurité et JWT

`SecurityConfig` configure Spring Security en mode **stateless** (pas de session serveur, chaque requête doit porter son propre jeton). `JwtAuthFilter` est un filtre Servlet (`OncePerRequestFilter`) inséré dans la chaîne de filtres Spring Security — c'est un exemple concret du pattern **Chain of Responsibility** déjà fourni par le framework : chaque filtre de la chaîne peut traiter la requête puis la transmettre au suivant. Ici, le filtre lit l'en-tête `Authorization: Bearer ...`, décode le JWT via `JwtTokenFactory`, et place l'identité du joueur dans le contexte de sécurité (`SecurityContextHolder`) — c'est ce qui permet ensuite à n'importe quel controller de récupérer `auth.getName()` pour obtenir le `playerId` de l'utilisateur courant, sans jamais revalider le mot de passe à chaque requête.

## 5. La couche application — l'orchestrateur

`application/usecase` contient les services applicatifs (`GameService` pour le solo, `MatchService` pour le multijoueur, `AuthService`, `LeaderboardService`…). **J'ai réservé cette couche à l'orchestration** : elle ne contient pas elle-même les règles fines du jeu (ça, c'est le domaine), mais elle sait dans quel ordre appeler les choses, gère les transactions (`@Transactional`), et passe par les ports pour lire et enregistrer.

Exemple révélateur, `GameService.placeTower` : le service charge la partie du joueur, vérifie le déblocage (qui dépend du compte, pas de la partie), puis délègue. La géométrie est jugée par `PlaceTowerService`, l'or et le statut par `Game` (`requireInProgress()`, `spendGold(...)`). L'or n'est débité qu'après la pose : un emplacement refusé ne coûte rien. C'est le rôle d'un « service applicatif » : il coordonne, le domaine décide des règles.

Toute partie est chargée par `loadOwnedGame`, qui répond « introuvable » pour la partie d'un autre joueur : confirmer qu'elle existe aiderait déjà un attaquant.

`GameService.startWave` illustre bien tout l'enchaînement des couches pour une seule action :

1. Charge `Game` et sa `GameMap` par le port `GameRepository`.
2. Demande au domaine de générer la vague (`waveFactory.createWave(...)`, avec le seed de la partie).
3. Demande au domaine de simuler la vague tick par tick (`waveSimulationService.simulate(...)`).
4. Demande à `Game` d'enregistrer la fin de vague (`completeWave` : or, défaite, palier de bonus), puis sauvegarde la partie, la carte et le meilleur score.
5. Retourne un `StartWaveResult` (le type de retour défini par le port `StartWaveUseCase`), que le controller transforme ensuite en `WaveResponse`.

C'est l'orchestration complète d'une requête, sans qu'aucune des étapes 2 et 3 (la vraie logique de jeu) ne sache qu'elle est appelée depuis un contexte HTTP transactionnel.

## 6. Le flux complet d'une requête, de bout en bout

Exemple : le frontend pose une tour (`POST /api/v1/games/{gameId}/towers`).

```
Frontend (HTTP + JSON)
   │
   ▼
JwtAuthFilter            → vérifie le token, identifie le joueur
   │
   ▼
GameController           → désérialise PlaceTowerRequest (DTO), construit PlaceTowerCommand
   │
   ▼
GameService               (couche application)
   │  - charge la partie du joueur et vérifie le déblocage de la tour
   │  - délègue l'or à Game et la géométrie à PlaceTowerService (domaine)
   ▼
PlaceTowerService          (domaine, implémente le port PlaceTowerUseCase)
   │  - crée un Tower, l'ajoute à la GameMap, vérifie le pathfinding
   ▼
GameRepository (port out)  → implémenté par GameRepositoryAdapter
   │
   ▼
GameMapMapper              → sérialise la GameMap en JSON
   │
   ▼
Spring Data JPA            → écrit en base PostgreSQL (or dans games, carte en jsonb dans castles)
   │
   ▼
GameController              → TowerResponse.from(tower) → JSON renvoyé au frontend
```

Chaque flèche traverse une frontière de couche, et à chaque frontière, l'objet qui circule change de forme (DTO → Command → objet domaine → JSON de persistance) — c'est exactement le but de l'architecture : chaque couche a sa propre représentation, adaptée à son métier.

## 7. Récapitulatif des design patterns utilisés (et où les trouver)

| Pattern | Où | À quoi il sert ici |
|---|---|---|
| **Hexagonal / Ports & Adapters** | Toute l'organisation `domain` / `application` / `infrastructure` | Isoler les règles du jeu de la technique (HTTP, JPA), pour pouvoir les tester et les faire évoluer sans tout casser. |
| **Adapter** | `GameRepositoryAdapter`, `PlayerRepositoryAdapter`, `StompMatchBroadcaster` | Faire parler un port du domaine (interface) avec une techno concrète (JPA), sans que le domaine la connaisse. |
| **Repository** | `GameJpaRepository`, `CastleJpaRepository`, `PlayerJpaRepository` | Accès aux données sans écrire de SQL pour les cas simples (fourni par Spring Data). |
| **DTO (Data Transfer Object)** | `infrastructure/web/dto/*` | Définir un contrat JSON stable, découplé du modèle domaine et des entités JPA. |
| **Factory Method** | `TowerResponse.from(...)`, `GameResponse.from(...)`, `WaveFactory.createWave(...)` | Centraliser la construction d'un objet (DTO ou vague de jeu) à un seul endroit. |
| **Command** | `PlaceTowerCommand`, `UpgradeTowerCommand`, `StartWaveCommand` (records imbriqués dans les ports "in") | Encapsuler une action et ses paramètres dans un seul objet passé au use case. |
| **Composite** | `WaveSegment`, `EnemyBurst`, `SequentialSegments`, `ThreatBudgetMix`, `WeightedChoice` (`domain/service`) | Composer la génération d'une vague d'ennemis à partir de briques combinables (voir `docs/GAME_DESIGN.md` §2.2), extensible à de futurs boss sans toucher au reste. |
| **Chain of Responsibility** | `JwtAuthFilter` dans la chaîne de filtres Spring Security | Authentifier la requête avant qu'elle n'atteigne le controller, de façon additive et indépendante des autres filtres. |
| **Polymorphisme par énumération** | `TowerType`, `EnemyType`, `DamageType` | Donner un comportement différent par "type" sans créer une hiérarchie de sous-classes Java. |
| **Centralized Exception Handling** (idiome Spring) | `GlobalExceptionHandler` (`@RestControllerAdvice`) | Traduire les exceptions métier du domaine en codes HTTP appropriés, à un seul endroit. |

## 8. Les tests

| Niveau | Où | Commande |
|---|---|---|
| Domaine et use cases, sans Spring ni base (doublures en mémoire dans `testing/`) | `src/test/java`, `*Test` | `./mvnw test` |
| Frontières d'architecture | `architecture/HexagonalArchitectureTest` | `./mvnw test` |
| Intégration : vrai PostgreSQL, migrations Flyway, HTTP et STOMP réels | `integration/`, `*IT` | `./mvnw verify -Pintegration` |
| Équilibrage : parties complètes jouées par un bot | `balance/BalanceHarnessTest` | `./mvnw test -Dtest=BalanceHarnessTest` |

Le profil `integration` vérifie aussi la couverture : le build échoue sous 80 % de lignes. C'est la commande que lance la CI.

## 9. En résumé

L'idée tient en une phrase : **le jeu au centre, la technique autour.**

Au centre, le **domaine** porte toutes les règles (tours, ennemis, vagues, économie) et ne connaît ni la base ni le web. La couche **application** coordonne les actions — créer une partie, poser une tour, lancer une vague. Et l'**infrastructure**, tout autour, gère la technique : HTTP, JSON, PostgreSQL.

Le point important : le domaine ne dépend jamais de la technique. Il déclare ce dont il a besoin (les *ports*), et l'infrastructure fournit l'implémentation (les *adapters*). Concrètement, ça me permet de tester toute la logique du jeu sans lancer de serveur ni de base, et de changer un choix technique (la base, un autre frontend) sans toucher aux règles.
