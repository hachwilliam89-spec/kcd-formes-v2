import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync, readFileSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { enregistrerPlacement } from './lib/catalog.mjs'

test('Le plateau d’essai reçoit les cartes et les tours, même sans décor déjà exporté', t => {
    const racine = mkdtempSync(join(tmpdir(), 'placement-'))
    t.after(() => rmSync(racine, { recursive: true, force: true }))
    const catalogue = { towers: [{ type: 'ARCHER' }], maps: [{ id: 'desert' }], forecasts: { desert: [] } }
    const dossier = join(racine, 'assets/baked')

    enregistrerPlacement(catalogue, dossier)

    const { towers, maps } = catalogue
    assert.deepEqual(JSON.parse(readFileSync(join(dossier, 'placement.json'), 'utf8')), { towers, maps })
})
