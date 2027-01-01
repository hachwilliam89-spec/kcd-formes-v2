import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { matchesGlob, posix } from 'node:path'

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
    for (const fichier of ['client-godot/project.godot', 'docs/CLIENT_GODOT.md', 'AGENTS.md', 'scripts/tester-godot.mjs']) {
        assert.equal(declencheUnDeploiement(fichier), false, fichier)
    }
})

test('Chaque source des images de production déclenche le déploiement', () => {
    const sources = ['docker-compose.prod.yml', '.github/workflows/deploy.yml']
    for (const [, contexte, dockerfile] of compose.matchAll(/context: (\S+)\n\s+dockerfile: (\S+)/g)) {
        sources.push(posix.join(contexte, 'src/exemple'), posix.join(contexte, dockerfile))
    }
    assert.ok(sources.length >= 6, 'les deux images du projet doivent être trouvées dans le fichier Compose')
    for (const source of sources) assert.equal(declencheUnDeploiement(source), true, source)
})

test('Les images sont construites sans attestation, pour garder le même identifiant à contenu égal', () => {
    const variable = deploiement.indexOf('export BUILDX_NO_DEFAULT_ATTESTATIONS=1')
    const construction = deploiement.indexOf('docker compose -f docker-compose.prod.yml')
    assert.ok(variable !== -1 && variable < construction)
})
