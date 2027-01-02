import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const client = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../client-godot')

// Étendue du jeu latin des polices Alegreya et Grenze. Le navigateur ne prête aucune police
// du système au jeu : tout autre symbole s'affiche comme un petit carré.
const ABSENT = /[^\u0000-\u00FF\u0131\u0152\u0153\u02BB-\u02DC\u2000-\u206F\u20AC\u2122\u2191\u2193\u2212\u2215]/u

test('les textes du jeu évitent les symboles absents des polices', () => {
  const fautifs = []
  for (const fichier of fs.readdirSync(client, { recursive: true })) {
    if (!/\.(gd|tscn)$/.test(fichier) || /^(\.godot|tests)\//.test(fichier)) continue
    fs.readFileSync(path.join(client, fichier), 'utf8').split('\n').forEach((ligne, i) => {
      for (const [texte] of ligne.replace(/^\s*#.*$/, '').matchAll(/"(?:[^"\\]|\\.)*"|#.*$/g)) {
        if (texte.startsWith('#')) break
        if (ABSENT.test(texte)) fautifs.push(`${fichier}:${i + 1} ${texte}`)
      }
    })
  }
  assert.deepEqual(fautifs, [])
})
