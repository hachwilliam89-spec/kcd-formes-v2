import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { cpSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join, matchesGlob, posix } from 'node:path'

const lire = chemin => readFileSync(new URL('../' + chemin, import.meta.url), 'utf8')
const deploiement = lire('.github/workflows/deploy.yml')
const compose = lire('docker-compose.prod.yml')

const declencheurPush = deploiement.match(/^  push:\n((?: {4}.*\n)+)/m)[1]
const blocChemins = declencheurPush.match(/^    paths:\n((?: {6}.*\n)+)/m)?.[1] ?? ''
const cheminsFiltres = [...blocChemins.matchAll(/^ {6}- "?([^"\n]+)"?$/gm)].map(([, chemin]) => chemin)

// Sans filtre, GitHub lance le déploiement pour n'importe quel fichier.
const declencheUnDeploiement = fichier =>
    cheminsFiltres.length === 0 || cheminsFiltres.some(filtre => matchesGlob(fichier, filtre))

test('Un changement absent des images de production ne déploie rien', () => {
    for (const fichier of ['docs/CLIENT_GODOT.md', 'AGENTS.md', 'scripts/tester-godot.mjs', '.github/workflows/version-du-jeu.yml']) {
        assert.equal(declencheUnDeploiement(fichier), false, fichier)
    }
})

test('Chaque source des images de production déclenche le déploiement', () => {
    const sources = ['docker-compose.prod.yml', '.github/workflows/deploy.yml',
        // Le jeu Godot arrive dans docker/jeu/export, construit par godot-ci.yml.
        'client-godot/project.godot', 'client-godot/game/hud/Hud.gd', 'scripts/exporter-jeu-web.sh',
        'scripts/visual-export/export.mjs', 'scripts/lib/catalog.mjs', '.github/workflows/godot-ci.yml']
    const contextes = [...compose.matchAll(/context: (\S+)\n\s+dockerfile: (\S+)/g)]
    for (const [, contexte, dockerfile] of contextes) {
        sources.push(posix.join(contexte, 'src/exemple'), posix.join(contexte, dockerfile))
    }
    assert.equal(contextes.length, 3, 'les images du backend, du site et du jeu viennent du fichier Compose')
    for (const source of sources) assert.equal(declencheUnDeploiement(source), true, source)
})

test('Les images sont construites sans attestation, pour garder le même identifiant à contenu égal', () => {
    const variable = deploiement.indexOf('export BUILDX_NO_DEFAULT_ATTESTATIONS=1')
    const construction = deploiement.indexOf('docker compose -f docker-compose.prod.yml')
    assert.ok(variable !== -1 && variable < construction)
})

test('Les ordinateurs restent sur Phaser tant que Godot n’est pas choisi', () => {
    assert.match(compose, /JEU_ORDINATEUR: \$\{JEU_ORDINATEUR:-phaser\}/)
})

test('Le choix de la version garde les autres réglages du serveur', () => {
    const serveur = mkdtempSync(join(tmpdir(), 'version-jeu-'))
    try {
        mkdirSync(join(serveur, 'scripts'))
        mkdirSync(join(serveur, 'bin'))
        cpSync(new URL('choisir-version-jeu.sh', import.meta.url), join(serveur, 'scripts/choisir-version-jeu.sh'))
        writeFileSync(join(serveur, 'bin/docker'), '#!/bin/sh\necho "$@" >> appels.txt\n', { mode: 0o755 })
        writeFileSync(join(serveur, '.env'), 'POSTGRES_USER=kcd\nJWT_SECRET=a$b=c')
        const choisir = version => execFileSync(join(serveur, 'scripts/choisir-version-jeu.sh'), [version], {
            env: { ...process.env, PATH: join(serveur, 'bin') + ':' + process.env.PATH }, stdio: 'pipe' })
        const reglages = () => readFileSync(join(serveur, '.env'), 'utf8')

        choisir('godot')
        assert.equal(reglages(), 'POSTGRES_USER=kcd\nJWT_SECRET=a$b=c\nJEU_ORDINATEUR=godot\n')
        choisir('phaser')
        assert.equal(reglages(), 'POSTGRES_USER=kcd\nJWT_SECRET=a$b=c\nJEU_ORDINATEUR=phaser\n')
        assert.throws(() => choisir('autre'))
        assert.match(reglages(), /JEU_ORDINATEUR=phaser/)

        // Le backend ne redémarre pas : les matchs en cours vivent dans sa mémoire.
        const appels = readFileSync(join(serveur, 'appels.txt'), 'utf8').trim().split('\n')
        assert.equal(appels.length, 2)
        for (const appel of appels) assert.match(appel, /up -d --no-deps --no-build frontend$/)
    } finally {
        rmSync(serveur, { recursive: true, force: true })
    }
})
