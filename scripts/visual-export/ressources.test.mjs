import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync, existsSync } from 'node:fs'
import { execFileSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

const racine = fileURLToPath(new URL('../../', import.meta.url))
test('Le jeu et les lanceurs fonctionnent sans le répertoire historique de sprites', () => {
    const fichiers = execFileSync('git', ['ls-files', '-z', 'client-godot', 'frontend-web', 'scripts', '.github/workflows'], {cwd: racine, encoding: 'utf8'})
    const restes = fichiers.split('\0').filter(nom => /\.(gd|tscn|tres|tsx?|css|sh|mjs|yml)$/.test(nom)
        && /\/sprites(?:\/|['"])/.test(readFileSync(racine + nom, 'utf8')))
    assert.deepEqual(restes, [])
})
test('L’accueil conserve le panorama Phaser et abandonne les anciennes scènes', () => {
    for (const nom of ['app/page.tsx','components/game/KingdomMenu.tsx']) {
        assert.match(readFileSync(racine + 'frontend-web/' + nom, 'utf8'), /<WarMap\b/)
    }
    for (const fichier of ['SeasonDiorama.tsx','EmberField.tsx']) {
        assert.equal(existsSync(racine + 'frontend-web/components/home/' + fichier), false)
    }
})
