import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const client = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../client-godot')

// Sans `layout_mode`, l'export Godot écrit `anchors_preset = 0` dans les scènes qui
// instancient ou héritent de l'élément : bien placé dans l'éditeur, il a une taille
// nulle dans le jeu exporté.
test('un élément ancré garde son placement une fois exporté', () => {
  const fautifs = []
  for (const fichier of fs.readdirSync(client, { recursive: true })) {
    if (!fichier.endsWith('.tscn') || fichier.startsWith('.godot')) continue
    for (const noeud of fs.readFileSync(path.join(client, fichier), 'utf8').split(/^(?=\[)/m)) {
      if (!noeud.startsWith('[node ') || !/^anchors_preset = /m.test(noeud) || /^layout_mode = /m.test(noeud)) continue
      fautifs.push(`${fichier} : ${noeud.match(/name="([^"]+)"/)[1]}`)
    }
  }
  assert.deepEqual(fautifs, [])
})
