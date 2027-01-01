#!/usr/bin/env node
// Enregistre la disposition des cartes et le catalogue des tours du backend pour
// le plateau d’essai Godot, sans exporter les décors (ni navigateur ni sprites).
// Usage : node scripts/visual-export/placement.mjs [--api http://localhost:8080]
import { parseArgs } from 'node:util'
import { fileURLToPath } from 'node:url'
import { CATALOG_OPTIONS, loadCatalog, enregistrerPlacement } from '../lib/catalog.mjs'

const { values: options } = parseArgs({ options: CATALOG_OPTIONS })
const dossier = fileURLToPath(new URL('../../client-godot/assets/baked/', import.meta.url))
enregistrerPlacement(await loadCatalog(options), dossier)
console.log('Cartes et tours du backend enregistrées dans ' + dossier)
