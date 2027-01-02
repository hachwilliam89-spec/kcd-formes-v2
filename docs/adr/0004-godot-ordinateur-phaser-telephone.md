# ADR 0004 — Godot sur ordinateur, Phaser sur téléphone pendant la transition

- **Statut** : Accepté
- **Date** : 2027-01-01
- **Décideur** : Kim

## Contexte

- Le client Godot utilise le pixel art en 2.5D pour le solo, la coop et le versus. L'[ADR 0001](0001-client-de-jeu-godot.md) prévoyait de remplacer Phaser partout en une fois.
- Sur téléphone, rien ne permet encore de le faire : le critère Android de l'ADR 0001 n'est pas mesuré, et le HUD solo n'est pas adapté aux petits écrans.
- La priorité de Kim est l'ordinateur.
- L'export web a besoin des décors peints par Phaser, donc d'un navigateur et du backend. Les musiques, générées par Kim et gardées hors du dépôt, n'existent que sur le serveur.

## Options étudiées

| Option | Pour | Contre |
|---|---|---|
| A. Attendre que Godot soit prêt sur téléphone | Une seule bascule | Aucun Android disponible : la version PC attend sans raison |
| B. Exporter le jeu sur le Mac et le copier sur le serveur | Aucune CI à écrire | Le jeu en ligne ne correspond plus à un commit ; dépend d'une machine |
| C. Exporter le jeu sur le serveur, dans l'image Docker | Un seul endroit | Navigateur, Java et Godot à construire sur un petit VPS |
| **D. Exporter le jeu dans la CI, puis choisir la version selon l'appareil** | Le jeu testé est celui qui est publié ; chaque appareil a la version qui lui convient | Deux clients en ligne pendant la transition |

## Décision

1. La CI exporte le jeu après ses tests. Un conteneur `jeu` le sert sous `/jouer/`.
2. Le site choisit la version selon l'appareil (`frontend-web/proxy.ts`) : Godot sur ordinateur, Phaser sur téléphone et tablette. Un iPad se présente comme un Mac : la page du jeu le reconnaît à son écran tactile et le renvoie. Un ordinateur sans WebGL 2 garde Phaser.
3. `JEU_ORDINATEUR` active Godot. Sa valeur par défaut est `phaser` : publier le code ne change pas le jeu des visiteurs.
4. Le workflow « Version du jeu » change cette valeur dans les deux sens, sans reconstruire le site ni redémarrer le backend.
5. Les musiques restent hors de l'export. Le jeu les lit sur le site, qui les sert déjà à Phaser.

## Conséquences

**Positives**
- Retour à Phaser en moins d'une minute.
- Le jeu Godot s'essaie en conditions réelles sur `/jouer/` avant la bascule.
- Un joueur connecté à Phaser garde son compte en passant à Godot.

**Négatives**
- Un merge du client Godot déploie désormais en production.
- Le déploiement est plus long : il attend l'export.
- Premier chargement d'environ 28 Mo, contre quelques mégaoctets pour Phaser. Les visites suivantes relisent la copie du navigateur.
- Les évolutions de règles doivent rester compatibles avec les deux clients.

## Fin de la transition

Quand Godot tient 60 images/s sur un Android milieu de gamme et que le HUD solo est adapté aux téléphones, `/jouer/` sert tous les appareils. Le code de jeu de `frontend-web`, `JEU_ORDINATEUR` et son workflow sont alors supprimés.
