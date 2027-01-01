#!/usr/bin/env bash
# Copie la base de production sur le serveur, avant chaque déploiement (deploy.yml).
# La copie contient des e-mails et des mots de passe chiffrés : elle ne quitte pas le
# serveur et rien de son contenu n'est affiché. Restauration : DEPLOY.md §7.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."

# Hors du dépôt : un nettoyage Git ne peut pas l'effacer.
dossier="${DOSSIER_SAUVEGARDES:-$HOME/sauvegardes-kcd}"
copies_gardees=5
# Laisse de quoi travailler à PostgreSQL et à Docker après la copie.
marge_octets=$((500 * 1024 * 1024))

abandonner() {
  echo "Sauvegarde impossible : $1. Les services n'ont pas été touchés." >&2
  exit 1
}

# Les identifiants viennent du conteneur : ils n'apparaissent pas ici.
dans_postgres() {
  docker compose -f docker-compose.prod.yml --env-file .env exec -T postgres sh -c "$1"
}

mkdir -p "$dossier"
chmod 700 "$dossier"
# Reste d'un déploiement interrompu.
rm -f "${dossier:?}"/base-*.partiel

taille_base=$(dans_postgres 'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -tAc "SELECT pg_database_size(current_database())"' </dev/null) \
  || abandonner "PostgreSQL ne répond pas"
[[ "$taille_base" =~ ^[0-9]+$ ]] || abandonner "taille de la base inconnue"
place_libre=$(($(df -Pk "$dossier" | awk 'NR == 2 { print $4 }') * 1024))
[ "$place_libre" -ge $((taille_base + marge_octets)) ] || abandonner "place disque insuffisante"

copie="$dossier/base-$(date -u +%Y%m%d-%H%M%S).dump"
partielle="$copie.partiel"
trap 'rm -f "${partielle:?}"' EXIT

dans_postgres 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --format=custom' </dev/null >"$partielle" \
  || abandonner "la copie a échoué"
[ -s "$partielle" ] || abandonner "la copie est vide"
# Relit tout le fichier, sans rien écrire : une copie tronquée est refusée.
dans_postgres 'pg_restore --file=/dev/null' <"$partielle" || abandonner "la copie est illisible"
mv "$partielle" "$copie"

# Le nom contient la date : l'ordre alphabétique est l'ordre chronologique.
copies=("$dossier"/base-*.dump)
for ((i = 0; i < ${#copies[@]} - copies_gardees; i++)); do
  ancienne="${copies[$i]}"
  rm -- "${ancienne:?}"
done
echo "Base sauvegardée : $(basename "$copie") ($(wc -c <"$copie" | tr -d ' ') octets)"
