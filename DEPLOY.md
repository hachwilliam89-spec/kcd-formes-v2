# Déploiement — War Seasons (VPS + Docker)

Stack de prod : **Traefik mutualisé du VPS** (entrée 80/443, HTTPS automatique, stack `/opt/edge`) → **frontend** Next.js (standalone) + **backend** Spring Boot → **PostgreSQL**. Ce projet est orchestré par `docker-compose.prod.yml`. Le proxy est partagé avec les autres projets du VPS et vit dans le dépôt `vps-edge` (voir `docs/adr/0002-proxy-mutualise-traefik.md`).

## 1. Les assets (important)

Les graphismes du jeu (`frontend-web/public/sprites/`, licence CraftPix Free) sont **gitignorés** : ils ne sont jamais poussés sur git. La licence autorise leur usage *dans le jeu déployé*, mais pas la redistribution des fichiers sources. On les transfère donc à part et ils sont **bakés dans l'image Docker du front** au build.

Sur ta machine de dev (où les assets existent) :

```bash
./scripts/pack-assets.sh              # crée kcd-assets.tgz
scp kcd-assets.tgz user@vps:~/kcd-formes-v2/
```

Sur le VPS (une seule fois, puis à chaque changement d'assets) :

```bash
cd ~/kcd-formes-v2
./scripts/unpack-assets.sh            # restaure frontend-web/public/sprites/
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

Géré par le proxy mutualisé (Traefik + Let's Encrypt) : rien à configurer dans ce dépôt. Les routes du projet sont les labels `traefik.*` de `docker-compose.prod.yml` : `/api` et `/ws` vers le backend, tout le reste vers le front. Les adresses `/api/v1/auth` (connexion, inscription) ont en plus une limite d'essais par adresse IP ; elle n'existe donc qu'en production, pas en local.

## 5. CI/CD (GitHub Actions)

- **`backend-ci.yml`** : tests unitaires, d'architecture et d'intégration (vrai PostgreSQL), seuil de couverture.
- **`codeql.yml`** : analyse de sécurité du code, sur chaque PR et chaque lundi.
- **`frontend-ci.yml`** : lint + typecheck + build du front (sans assets, ça suffit). Le nombre d'avertissements ESLint ne peut que baisser.
- **`deploy.yml`** : à chaque push sur `main` qui touche `backend/`, `frontend-web/`, `docker/`, `docker-compose.prod.yml` ou `deploy.yml`, relance les tests du backend et du frontend, puis, s'ils passent, se connecte en SSH au VPS et relance la stack. Secrets à définir dans *Settings → Secrets and variables → Actions* :
  - `VPS_HOST`, `VPS_USER`, `VPS_SSH_KEY` (clé privée), `VPS_PORT` (optionnel), `VPS_APP_DIR` (optionnel, défaut `~/kcd-formes-v2`).
  - Prérequis : dépôt déjà cloné sur le VPS et assets déjà déposés (étape 1).

Flux : une branche par étape, créée depuis `main` ; le merge dans `main` (en terminal, une fois les tests verts) déclenche le déploiement. Un merge limité au client Godot, à la doc ou aux scripts ne déploie rien. Une nouvelle source des images de prod s'ajoute à la liste `paths` de `deploy.yml` ; `node --test scripts/deploiement.test.mjs` vérifie cette liste. Si un test échoue, rien n'est déployé et la version en ligne reste en place. Relancer un ancien déploiement depuis l'onglet *Actions* remet en ligne exactement ce commit.
