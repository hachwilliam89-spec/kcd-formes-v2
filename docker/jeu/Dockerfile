# ── Jeu Godot, export web servi sous /jouer/ ──────────────────────────────
# Contexte de build attendu : ./docker/jeu, rempli par scripts/exporter-jeu-web.sh
FROM nginxinc/nginx-unprivileged:1.29-alpine
COPY jeu.conf /etc/nginx/conf.d/default.conf
COPY export /srv/jouer
EXPOSE 8080
