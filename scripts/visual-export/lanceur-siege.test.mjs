import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { resolve } from 'node:path'
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

const racine = fileURLToPath(new URL('../../', import.meta.url))
const projet = resolve(racine, 'client-godot')

for (const [mode, scene] of [['boss', 'EssaiSiege'], ['tours', 'EssaiPlacement']]) {
    const lanceur = resolve(racine, 'scripts/essayer-' + mode + '.command')
    test(mode + ' — le double-clic importe les classes avant la scène', t => verifier(t, lanceur, scene, 0))
    test(mode + ' — un import en échec bloque le lancement', t => verifier(t, lanceur, scene, 1))
}

function verifier(t, lanceur, scene, code) {
    const dossier = mkdtempSync(resolve(tmpdir(), 'essai siege-'))
    t.after(() => rmSync(dossier, { recursive: true, force: true }))
    // Aucun éditeur ni moteur pendant le test, même si Godot est installé.
    const doublure = resolve(dossier, 'moteur factice')
    writeFileSync(doublure, `#!/bin/sh
printf '%s\\n' "$@" >> "$JOURNAL"
if [ "$1" = "--headless" ]; then exit ${code}; fi
`, { mode: 0o755 })
    const journal = resolve(dossier, 'appels')
    const resultat = spawnSync(lanceur, [], {
        cwd: dossier, env: { GODOT: doublure, JOURNAL: journal, PATH: '/usr/bin:/bin' },
    })
    assert.ifError(resultat.error)
    assert.equal(resultat.status, code, resultat.stderr.toString())
    const attendu = ['--headless', '--path', projet, '--import']
    if (!code) attendu.push('--path', projet, `res://game/bench/${scene}.tscn`)
    assert.deepEqual(readFileSync(journal, 'utf8').trim().split('\n'), attendu)
}
