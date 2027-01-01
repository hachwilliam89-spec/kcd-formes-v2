import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Build "standalone" : Next produit un serveur Node autonome minimal
  // (.next/standalone) avec uniquement les dépendances nécessaires — idéal pour
  // une image Docker légère (voir frontend-web/Dockerfile).
  output: "standalone",
  // Le jeu Godot vit sous /jouer/ (proxy.ts). Next retirerait la barre finale par une
  // redirection permanente, que le navigateur retient : elle tournerait en boucle avec
  // celle du conteneur du jeu, qui l'ajoute.
  skipTrailingSlashRedirect: true,
  // NB : Next 16 ne lance plus ESLint pendant `next build` (seul le typecheck TS
  // bloque). Le lint tourne à part en CI (frontend-ci).
};

export default nextConfig;
