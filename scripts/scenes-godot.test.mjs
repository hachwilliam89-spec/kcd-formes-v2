import { test } from 'node:test'
import assert from 'node:assert/strict'
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const client = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../client-godot')

// Sans `layout_mode` sur la racine, l'export Godot écrit `anchors_preset = 0` sur
// chaque instance : la fenêtre est bien placée dans l'éditeur, mais réduite à rien dans le jeu exporté.
test('une scène ancrée garde son placement une fois exportée', () => {
  const fautives = fs.readdirSync(client, { recursive: true })
    .filter(f => f.endsWith('.tscn') && !f.startsWith('.godot'))
    .filter(f => {
      const racine = fs.readFileSync(path.join(client, f), 'utf8').match(/^\[node [^\n]*\n[^[]*/m)?.[0] ?? ''
      return /^anchors_preset = /m.test(racine) && !/^layout_mode = /m.test(racine)
    })
  assert.deepEqual(fautives, [])
})
