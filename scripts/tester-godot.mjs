// Exécuter depuis la racine. Le moteur peut quitter avec succès après une erreur de script.
import { cpSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { basename, join, relative, resolve, sep } from 'node:path'
import { spawnSync } from 'node:child_process'

const source = resolve('client-godot')
const copie = mkdtempSync(join(tmpdir(), 'war-seasons-'))
const exclusions = new Set(['.godot', 'build', 'override.cfg', 'addons/godot_mcp'])

function verifier(nom, ...argumentsGodot) {
    const resultat = spawnSync('godot', ['--headless', '--path', copie, ...argumentsGodot], {
        timeout: 45000, killSignal: 'SIGKILL', encoding: 'utf8', maxBuffer: 8 * 1024 * 1024,
        env: { ...process.env, HOME: copie, XDG_DATA_HOME: copie, XDG_CONFIG_HOME: copie, XDG_CACHE_HOME: copie }
    })
    const journal = [resultat.stdout, resultat.stderr].join('\n')
    if (resultat.status !== 0 || /(?:SCRIPT ERROR|ERROR):/.test(journal)) {
        console.error(nom, resultat.error ?? resultat.signal ?? resultat.status, journal)
        process.exitCode = 1
        return false
    }
    console.log('OK', nom)
    if (journal.includes('WARNING:')) console.warn(journal)
    return true
}

try {
    cpSync(source, copie, { recursive: true, filter: chemin => {
        const fichier = relative(source, chemin).split(sep).join('/')
        // Comme sur le web, MusiqueEnLigne doit demander les pistes au serveur de test
        // même si le développeur les possède sur son poste. Les bruitages restent locaux.
        return !exclusions.has(fichier) && !/^assets\/sounds\/music_[^/]+\.mp3(?:\.import)?$/.test(fichier)
    } })
    const projet = join(copie, 'project.godot')
    const config = readFileSync(projet, 'utf8')
        .replace(/^config\/name=.*$/m, 'config/name="Essai-' + basename(copie) + '"')
        .replace(/"res:\/\/addons\/godot_mcp\/plugin.cfg"/g, '')
    if (!config.includes('config/name="Essai-')) throw Error('Isolation du compte impossible')
    writeFileSync(projet, config)
    const tests = readdirSync(join(copie, 'tests')).filter(nom => nom.endsWith('.gd')).sort()
    if (!tests.length) throw Error('Aucun script de test Godot')
    if (verifier('Import', '--import')) {
        for (const nom of tests) verifier(nom, '--script', 'res://tests/' + nom)
    }
} finally {
    rmSync(copie, { recursive: true, force: true })
}
