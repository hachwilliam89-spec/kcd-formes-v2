import { afterEach, beforeEach, test } from 'node:test'
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { chmodSync, cpSync, existsSync, mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const deploiement = readFileSync(new URL('../.github/workflows/deploy.yml', import.meta.url), 'utf8')

// Remplace Docker : répond à la place de PostgreSQL.
const fauxDocker = `#!/bin/sh
case "$*" in
  *pg_database_size*) echo "\${TAILLE_BASE:-1000}" ;;
  *pg_dump*) printf '%s' "$CONTENU"; exit "\${CODE_COPIE:-0}" ;;
  *pg_restore*) cat >/dev/null; exit "\${CODE_RELECTURE:-0}" ;;
  *) exit 9 ;;
esac
`
let serveur, copies

beforeEach(() => {
    serveur = mkdtempSync(join(tmpdir(), 'sauvegarde-'))
    copies = join(serveur, 'copies')
    mkdirSync(join(serveur, 'scripts'))
    mkdirSync(join(serveur, 'bin'))
    writeFileSync(join(serveur, 'bin/docker'), fauxDocker, { mode: 0o755 })
    writeFileSync(join(serveur, '.env'), '')
    const script = new URL('sauvegarder-base.sh', import.meta.url)
    if (existsSync(script)) cpSync(script, join(serveur, 'scripts/sauvegarder-base.sh'))
})
afterEach(() => rmSync(serveur, { recursive: true, force: true }))

const sauvegarder = (reglages = {}) => spawnSync('bash', [join(serveur, 'scripts/sauvegarder-base.sh')], {
    encoding: 'utf8',
    env: { ...process.env, PATH: join(serveur, 'bin') + ':' + process.env.PATH, DOSSIER_SAUVEGARDES: copies,
        CONTENU: 'joueur@example.com', ...reglages },
})
const fichiers = () => existsSync(copies) ? readdirSync(copies).sort() : []
const droits = chemin => (statSync(chemin).mode & 0o777).toString(8)

test('La copie est lisible par son seul propriétaire et son contenu reste hors du journal', () => {
    mkdirSync(copies)
    chmodSync(copies, 0o755)
    const resultat = sauvegarder()
    assert.equal(resultat.status, 0, resultat.stderr)
    assert.equal(fichiers().length, 1)
    assert.match(fichiers()[0], /^base-\d{8}-\d{6}\.dump$/)
    assert.equal(droits(join(copies, fichiers()[0])), '600')
    assert.equal(droits(copies), '700')
    assert.doesNotMatch(resultat.stdout + resultat.stderr, /joueur@/)
})

for (const [cas, reglages] of [
    ['la copie échoue en route', { CODE_COPIE: '1' }],
    ['la copie est vide', { CONTENU: '' }],
    ['la copie est illisible', { CODE_RELECTURE: '1' }],
    ['le disque est trop plein', { TAILLE_BASE: '900000000000000' }],
    ['la taille de la base est inconnue', { TAILLE_BASE: 'erreur' }],
]) {
    test(`Le script échoue et garde les anciennes copies quand ${cas}`, () => {
        mkdirSync(copies)
        const anciennes = [1, 2, 3, 4, 5].map(jour => `base-2026010${jour}-120000.dump`)
        for (const nom of anciennes) writeFileSync(join(copies, nom), 'ancienne')
        const resultat = sauvegarder(reglages)
        assert.equal(resultat.status, 1, resultat.stderr)
        assert.match(resultat.stderr, /Sauvegarde impossible/)
        assert.deepEqual(fichiers(), anciennes)
    })
}

test('Seules les cinq copies les plus récentes sont gardées', () => {
    mkdirSync(copies)
    for (const jour of [1, 2, 3, 4, 5, 6]) writeFileSync(join(copies, `base-2026010${jour}-120000.dump`), 'ancienne')
    writeFileSync(join(copies, 'note.txt'), 'à garder')
    assert.equal(sauvegarder().status, 0)
    const gardees = fichiers()
    assert.equal(gardees.length, 6)
    assert.deepEqual(gardees.slice(0, 4), [3, 4, 5, 6].map(jour => `base-2026010${jour}-120000.dump`))
    assert.ok(gardees.includes('note.txt'))
})

test('Le déploiement copie la base avant de toucher aux services, et s’arrête en cas d’échec', () => {
    const script = deploiement.slice(deploiement.indexOf('script: |'))
    const copie = script.indexOf('\n            ./scripts/sauvegarder-base.sh\n')
    assert.ok(script.indexOf('set -e') < copie && copie !== -1)
    assert.ok(script.indexOf('git reset --hard') < copie, 'le script du commit déployé')
    assert.ok(copie < script.indexOf('rm -rf docker/jeu/export'))
    assert.ok(copie < script.indexOf('docker compose -f docker-compose.prod.yml'))
})
