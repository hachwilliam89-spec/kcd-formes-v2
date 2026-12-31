import { test } from 'node:test'
import assert from 'node:assert/strict'
import { copyFileSync, mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'

function lancer(t, editeur, port) {
    const dossier = mkdtempSync(join(tmpdir(), 'Essai MCP '))
    t.after(() => rmSync(dossier, { recursive: true, force: true }))
    const projet = join(dossier, 'client-godot')
    mkdirSync(join(projet, 'addons/godot_mcp'), { recursive: true })
    writeFileSync(join(projet, 'addons/godot_mcp/plugin.cfg'), '')
    writeFileSync(join(projet, 'project.godot'), '[godot_mcp]\nserver/port=6581\n')
    const bin = join(dossier, 'scripts')
    mkdirSync(bin)
    const script = join(bin, 'ouvrir-godot-mcp.command')
    copyFileSync(new URL('./ouvrir-godot-mcp.command', import.meta.url), script)
    const commandes = {
        godot: 'echo "Lancement $*"',
        brew: 'echo /tmp',
        ps: 'echo "123 godot --editor --path $CIBLE"',
        lsof: 'echo "$PORT"'
    }
    for (const [nom, contenu] of Object.entries(commandes)) {
        writeFileSync(join(bin, nom), '#!/bin/bash\n' + contenu, {mode: 0o700})
    }
    return spawnSync('/bin/bash', [script], { encoding: 'utf8',
        env: { PATH: bin + ':/usr/bin:/bin', CIBLE: editeur ? projet : projet + '-autre', PORT: port } })
}

test('Un deuxième lancement garde le serveur existant', t => {
    const r = lancer(t, true, '123')
    assert.equal(r.status, 0)
    assert.match(r.stdout, /déjà ouvert/)
    assert.doesNotMatch(r.stdout, /Lancement/)
})
test('Un éditeur sans serveur ne provoque pas de doublon', t => {
    const r = lancer(t, true, '')
    assert.notEqual(r.status, 0)
    assert.doesNotMatch(r.stdout, /Lancement/)
})
test('Un autre processus sur le port bloque le lancement', t => {
    const r = lancer(t, false, '456')
    assert.notEqual(r.status, 0)
    assert.match(r.stderr, /6581/)
})
test('Un autre projet avec un port libre laisse démarrer War Seasons', t => {
    assert.match(lancer(t, false, '').stdout, /Lancement --editor --path .*client-godot/)
})
