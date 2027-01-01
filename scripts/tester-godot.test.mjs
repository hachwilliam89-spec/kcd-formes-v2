import { test } from 'node:test'
import assert from 'node:assert/strict'
import { mkdtempSync, mkdirSync, writeFileSync, rmSync, readFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

test('Le contrôle isole le joueur, détecte les erreurs malgré un code zéro et poursuit les autres tests', t => {
    const racine = mkdtempSync(join(tmpdir(), 'essai-godot-'))
    t.after(() => rmSync(racine, { recursive: true, force: true }))
    const projet = join(racine, 'client-godot')
    mkdirSync(join(projet, 'tests'), { recursive: true })
    const sons = join(projet, 'assets', 'sounds')
    mkdirSync(sons, { recursive: true })
    for (const nom of ['music_siege.mp3', 'music_siege.mp3.import', 'gold.mp3']) writeFileSync(join(sons, nom), 'local')
    const config = '[application]\nconfig/name="War Seasons"\n'
    writeFileSync(join(projet, 'project.godot'), config)
    writeFileSync(join(projet, 'override.cfg'), 'privé')
    for (const nom of ['A', 'B']) writeFileSync(join(projet, 'tests', nom + '.gd'), '')
    writeFileSync(join(racine, 'godot'), `#!/bin/sh
test ! -f "$3/override.cfg" && grep -q 'config/name="Essai-' "$3/project.godot" || exit 7
test ! -f "$3/assets/sounds/music_siege.mp3" && test ! -f "$3/assets/sounds/music_siege.mp3.import" || exit 8
test -f "$3/assets/sounds/gold.mp3" || exit 9
case "$5" in
  */A.gd) echo 'SCRIPT ERROR: exemple' >&2 ;;
  */B.gd) echo ok > suite ;;
esac
exit 0
`, { mode: 0o700 })
    const script = fileURLToPath(new URL('./tester-godot.mjs', import.meta.url))
    const resultat = spawnSync(process.execPath, [script], { cwd: racine, encoding: 'utf8',
        env: { ...process.env, PATH: racine + ':' + process.env.PATH } })
    assert.match(resultat.stderr, /SCRIPT ERROR: exemple/)
    assert.equal(resultat.status, 1)
    assert.equal(readFileSync(join(sons, 'music_siege.mp3'), 'utf8'), 'local')
    assert.equal(readFileSync(join(racine, 'suite'), 'utf8').trim(), 'ok')
    assert.equal(readFileSync(join(projet, 'project.godot'), 'utf8'), config)
})

test('Les exports écartent le serveur MCP et les réglages réseau locaux', () => {
    const fichier = new URL('../client-godot/export_presets.cfg', import.meta.url)
    const filtres = readFileSync(fichier, 'utf8').match(/^exclude_filter=.*$/gm)
    assert.ok(filtres.length >= 2)
    for (const filtre of filtres) {
        assert.match(filtre, /addons\/godot_mcp\/\*/)
        assert.match(filtre, /override\.cfg/)
    }
})
