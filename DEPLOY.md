# Déploiement — War Seasons (VPS + Docker)

Stack de prod : **Traefik mutualisé du VPS** (entrée 80/443, HTTPS automatique, stack `/opt/edge`) → **frontend** Next.js (standalone) + **jeu** (export web de Godot, nginx) + **backend** Spring Boot → **PostgreSQL**. Ce projet est orchestré par `docker-compose.prod.yml`. Le proxy est partagé avec les autres projets du VPS et vit dans le dépôt `vps-edge` (voir `docs/adr/0002-proxy-mutualise-traefik.md`).

## 1. Les assets (important)

Les graphismes de Phaser sont inclus dans le dépôt. Le transfert séparé concerne uniquement les musiques privées.

Sur ta machine de dev (où les assets existent) :

```bash
./scripts/pack-assets.sh              # crée kcd-assets.tgz
scp kcd-assets.tgz user@vps:~/kcd-formes-v2/
```

Sur le VPS (une seule fois, puis à chaque changement d'assets) :

```bash
cd ~/kcd-formes-v2
./scripts/unpack-assets.sh            # restaure les musiques privées
```

## 2. Configuration

```bash
cp .env.example .env
# Éditer .env : POSTGRES_PASSWORD (fort), JWT_SECRET (≥32 caractères aléatoires),
# SPRING_PROFILES_ACTIVE=prod
```

## 3. Lancer / mettre à jour

```bash
BUILDX_NO_DEFAULT_ATTESTATIONS=1 docker compose -f docker-compose.prod.yml --env-file .env up -d --build
```

Sans cette variable, Docker ajoute à chaque image une attestation datée : l'image change d'identifiant même à contenu égal, et Compose redémarre tous les services. Avec elle, seuls les services réellement modifiés redémarrent (Docker Compose 2.39 ou plus récent). C'est important pour le backend : les matchs en cours vivent en mémoire et sont perdus à chaque redémarrage.

Prérequis : la stack `/opt/edge` tourne (elle crée le réseau `edge`). Le site est servi en HTTPS sur `kcd-formes.fr` via Traefik. Flyway applique les migrations au démarrage du backend. Aucun conteneur de ce projet ne publie de port : seul Traefik est exposé.

## 4. HTTPS

Géré par le proxy mutualisé (Traefik + Let's Encrypt) : rien à configurer dans ce dépôt. Les routes du projet sont les labels `traefik.*` de `docker-compose.prod.yml` : `/api` et `/ws` vers le backend, `/jouer/` vers le jeu Godot, tout le reste vers le front. Les adresses `/api/v1/auth` (connexion, inscription, essai sans compte) ont en plus une limite d'essais par adresse IP ; elle n'existe donc qu'en production, pas en local.

## 5. CI/CD (GitHub Actions)

- **`backend-ci.yml`** : tests unitaires, d'architecture et d'intégration (vrai PostgreSQL), seuil de couverture.
- **`godot-ci.yml`** : tests des scripts et de Godot, puis export web du jeu, ouvert dans Chrome.
- **`version-du-jeu.yml`** : choix du jeu sur ordinateur (§6).
- **`codeql.yml`** : analyse de sécurité du code, sur chaque PR et chaque lundi.
- **`frontend-ci.yml`** : lint + typecheck + build du front (sans assets, ça suffit). Le nombre d'avertissements ESLint ne peut que baisser.
- **`deploy.yml`** : à chaque push sur `main` qui touche une source de la prod (liste `paths` du workflow), relance les tests du backend, du frontend et de Godot, puis, s'ils passent, envoie l'export web du jeu au VPS, copie la base (§7) et relance la stack. Secrets à définir dans *Settings → Secrets and variables → Actions* :
  - `VPS_HOST`, `VPS_USER`, `VPS_SSH_KEY` (clé privée), `VPS_PORT` (optionnel), `VPS_APP_DIR` (optionnel, défaut `~/kcd-formes-v2`).
  - Prérequis : dépôt déjà cloné sur le VPS et musiques déposées pour la bande-son (étape 1).

Flux : une branche par étape, créée depuis `main` ; le merge dans `main` (en terminal, une fois les tests verts) déclenche le déploiement. Un merge limité à la doc ou aux scripts de test ne déploie rien. Seuls les services modifiés redémarrent : un merge du client Godot ne coupe pas les matchs. Une nouvelle source des images de prod s'ajoute à la liste `paths` de `deploy.yml` ; `node --test scripts/deploiement.test.mjs` vérifie cette liste. Si un test échoue, rien n'est déployé et la version en ligne reste en place. Relancer un ancien déploiement depuis l'onglet *Actions* remet en ligne exactement ce commit.

## 6. Version du jeu : Godot ou Phaser

Sur ordinateur, le site ouvre Godot ou Phaser ; les téléphones gardent Phaser (`docs/adr/0004-godot-ordinateur-phaser-telephone.md`). Au premier déploiement, tout le monde reste sur Phaser, et Godot s'essaie sur `kcd-formes.fr/jouer/`.

**Passer à Godot, ou revenir à Phaser** : sur GitHub, *Actions* → *Version du jeu* → *Run workflow*, puis choisir `godot` ou `phaser`. Le site redémarre en quelques secondes, sans couper les matchs, et le workflow vérifie le résultat en ligne. Le choix est gardé dans le `.env` du serveur (`JEU_ORDINATEUR`) et survit aux déploiements.

Sans GitHub, sur le VPS : `./scripts/choisir-version-jeu.sh phaser`.

Pour comparer sans rien changer pour les autres, ouvrir `kcd-formes.fr/?version=phaser`. Ce choix dure jusqu'à la fermeture du navigateur, ou jusqu'à `kcd-formes.fr/?version=godot`.

## 7. Sauvegarde et restauration de la base

Avant chaque déploiement, `scripts/sauvegarder-base.sh` copie la base dans `~/sauvegardes-kcd` sur le VPS et garde les cinq dernières copies. Si la copie échoue, est vide ou illisible, ou si le disque est trop plein, le déploiement s'arrête et la version en ligne continue de tourner. Ces fichiers contiennent des e-mails et des mots de passe chiffrés : ne pas les sortir du serveur. Ils ne protègent pas de la perte du VPS lui-même.

**Revenir à l'ancienne version suffit le plus souvent** : relancer le déploiement précédent depuis *Actions* (§5). Restaurer seulement si les données sont abîmées, car tout ce qui a été joué depuis la copie est perdu.

Sur le VPS, dans le dépôt :

```bash
ls -l ~/sauvegardes-kcd                      # choisir la copie
COPIE=~/sauvegardes-kcd/base-AAAAMMJJ-HHMMSS.dump
dc() { docker compose -f docker-compose.prod.yml --env-file .env "$@"; }
dc stop backend                              # plus aucune écriture
# Supprime la base actuelle, puis la recrée depuis la copie.
dc exec -T postgres sh -c 'pg_restore -U "$POSTGRES_USER" -d postgres --clean --if-exists --create --exit-on-error' < "$COPIE"
```

Ensuite, relancer depuis *Actions* le déploiement de la version voulue, ou `dc start backend` pour garder la version installée (Flyway réapplique alors ses migrations).
