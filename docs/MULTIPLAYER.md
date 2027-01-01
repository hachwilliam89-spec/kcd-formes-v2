# Multijoueur temps réel

Statut : **coop** et **versus** à deux joueurs en place. L'asymétrique reste une idée (§ 8).

## 1. Principe

En **solo**, une vague est **calculée d'un coup** par le serveur (`WaveSimulationService`), puis **rejouée** tick par tick par le client.

En **multijoueur**, le serveur garde l'état du match en mémoire et l'avance en continu, **un tick toutes les 120 ms** (environ 8 par seconde). Après chaque tick, il diffuse un snapshot. Les joueurs n'envoient que des **intentions** (poser une tour, envoyer un ennemi…), que le serveur valide.

Le tick du multijoueur dure exactement un tick du solo : les dégâts, vitesses et cadences se transposent sans mise à l'échelle. `MatchEngine` reprend les particularités des unités du solo et partage avec lui les types, la carte, le terrain saisonnier et le calcul de chemin.

## 2. Architecture

```
domain/
  model/match/     Match (lobby, joueurs, actions en attente), MatchCommand,
                   MatchGameState (un plateau), LiveEnemy, SendCatalog
  service/         MatchEngine : start(carte), step(état, durée)
  port/out/        MatchRepository, MatchBroadcaster, PlayerPresence
application/
  usecase/         MatchService : lobby, réception des actions, chat
                   MatchCommandService : valide et applique les actions en attente
                   AbandonedMatchService : efface les matchs désertés
infrastructure/
  scheduler/       MatchTicker : avance les matchs en cours, désigne le vainqueur
                   AbandonedMatchCleaner : passe toutes les 30 s
  ws/              MatchStompController (entrée), StompMatchBroadcaster (sortie),
                   StompAuthChannelInterceptor (JWT à la connexion),
                   StompAccessChannelInterceptor (droits par destination), StompPlayerPresence
  persistence/     InMemoryMatchRepository
```

Rien n'est enregistré en base : ni l'état d'un match, ni son résultat. Un redémarrage du serveur met fin aux matchs en cours.

## 3. Règles

| | Coop | Versus |
|---|---|---|
| Plateau | un seul, partagé | un par joueur, sur la même carte |
| Or et château | communs | propres à chacun |
| Fin | le château tombe | il reste au plus un château debout ; si les deux tombent au même tick, le plus de kills gagne |
| Envoi d'ennemis | non | oui : coûte de l'or, augmente le revenu versé à chaque nouvelle vague |

- **Vagues** : elles s'enchaînent sans attendre que le plateau soit vide.
- **Bonus** : un choix offert tous les 50 ennemis tués (or, réparation du château ou des tours).
- **Défense du château** : elle achève les fuyards, sans rapporter d'or, comme en solo.
- **Plafond** : 80 ennemis simultanés par plateau. Au-delà, l'apparition des vagues attend, pour borner le coût d'un tick.

## 4. Protocole STOMP

WebSocket natif sur `/ws`, sans SockJS. Le JWT est vérifié à la trame `CONNECT`, qui refuse aussi les invités (jeu sans compte) ; ensuite, l'identité du joueur vient toujours de la connexion, jamais du message.

**Client → serveur**

| Destination | Contenu | Effet |
|---|---|---|
| `/app/match/create` | `{ mode, mapId }` | crée un lobby (coop par défaut) |
| `/app/match/join` | `{ code }` | rejoint par le code à 4 caractères ; un membre reprend sa partie |
| `/app/match/{id}/ready` | `{ ready }` | prêt ou non |
| `/app/match/{id}/start` | — | démarre, si le lobby est plein et tout le monde prêt |
| `/app/match/{id}/tower` | `{ type, x, y }` | pose une tour |
| `/app/match/{id}/send` | `{ type }` | envoie un ennemi à l'adversaire (versus) |
| `/app/match/{id}/bonus` | `{ type }` | choisit un bonus |
| `/app/match/{id}/chat` | `{ text }` | message, 300 caractères au plus |
| `/app/match/{id}/leave` | — | quitte |

**Serveur → client**

| Abonnement | Contenu |
|---|---|
| `/user/queue/match` | réponse à `create` et `join` |
| `/user/queue/errors` | motif d'un refus |
| `/topic/match/{id}` | lobby : joueurs, prêts, statut |
| `/topic/match/{id}/state` | coop : snapshot du plateau, à chaque tick |
| `/topic/match/{id}/player/{playerId}` | versus : son plateau complet et un résumé de l'adversaire |
| `/topic/match/{id}/chat` | chat |

En versus, chaque joueur a son canal : le message est plus léger, et un client lent ne ralentit pas l'autre.

Les conseils du Héraut restent locaux au client. Ils ne transitent jamais par le canal de chat et ne suspendent pas la simulation. Dans Godot, la surbrillance et la progression survivent à une coupure tant que la scène reste ouverte.

## 5. Boucle de tick

`MatchTicker` parcourt tous les matchs en cours, **dans un seul thread**. Pour chacun :

1. les actions reçues depuis le tick précédent sont validées et appliquées, dans l'ordre (`MatchCommandService`) ;
2. `MatchEngine.step` avance la partie ;
3. le snapshot est diffusé, puis la fin de partie est testée.

Les actions arrivent sur les threads STOMP, qui ne touchent jamais un plateau : ils les mettent en file dans le `Match`. Sans cette file, une tour posée pendant un tick pouvait faire échouer la boucle pour toutes les parties. Un refus (or insuffisant, case occupée…) part donc au tick suivant, 120 ms plus tard au plus, sur `/user/queue/errors`. La file est bornée à 64 actions par match.

Une partie dont le tick échoue est signalée dans les journaux et n'arrête pas les autres.

## 6. Latence et reconnexion

- Les clients **interpolent** entre deux snapshots : le rendu reste fluide à 8 snapshots par seconde.
- En cas de coupure, les clients se reconnectent seuls au bout de 3 s et se réabonnent. Un chien de garde rouvre la connexion si les snapshots cessent d'arriver.
- Un joueur peut quitter un match pendant une coupure : son départ est envoyé au serveur dès la reconnexion. S'il ferme la page avant, le serveur n'en sait rien.
- Chaque snapshot est complet : un client qui revient n'a rien à rattraper.
- Un match dont **tous** les joueurs sont déconnectés est effacé au bout de 5 minutes. D'ici là, chacun peut le reprendre avec le code. S'il reste un joueur connecté, la partie est gardée.
- Pas encore fait côté serveur : signaler aux autres qu'un joueur est déconnecté.

## 7. Anti-triche

- Le serveur valide tout : appartenance au match, or, case, plafond de murs, type d'ennemi envoyable.
- Un joueur ne peut agir que sur un match dont il est membre et, en versus, sur son propre plateau.
- Chaque trame STOMP est contrôlée avant d'atteindre le broker (`StompAccessChannelInterceptor`). Un client ne publie que sur `/app/…`. Il ne s'abonne qu'à ses deux files privées et aux canaux des matchs dont il est membre ; en versus, la vue complète d'un plateau est réservée à son joueur. Les destinations génériques (`/topic/**`) sont refusées.
- Une trame refusée est ignorée et signalée dans les journaux, sans fermer la connexion.
- Limite connue : le droit est vérifié à l'abonnement. Un client modifié qui quitte un match sans se désabonner continue d'en recevoir les messages publics jusqu'à sa déconnexion.
- Les tests `MatchEngineTest`, `MatchServiceTest`, `MatchTickerTest`, `AbandonedMatchServiceTest`, `CoopMatchIT` et `MatchSecurityIT` couvrent ces règles, les deux derniers par de vraies connexions WebSocket.

## 8. Pistes

- Enregistrement des résultats, pour un historique et un classement multijoueur.
- Amélioration des tours et choix du ciblage en multijoueur (solo uniquement aujourd'hui).
- **Asymétrique live** : un joueur défend (commandes de tours), l'autre attaque (envoi d'ennemis avec budget et délai). Même moteur, autre jeu de commandes et équilibrage.
