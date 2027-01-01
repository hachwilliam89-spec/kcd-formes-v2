// Ouvre l'export web servi sous /jouer/ dans un vrai navigateur : il doit démarrer sans
// erreur sur ordinateur, et renvoyer les téléphones et les iPad vers la version Phaser.
// Usage : node scripts/visual-export/essai-jeu-web.mjs http://localhost:8090 [capture.png]
import { strict as assert } from 'node:assert'
import { chromium } from 'playwright-core'

const [adresse, capture] = process.argv.slice(2)
const IPHONE = 'Mozilla/5.0 (iPhone; CPU iPhone OS 19_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/19.0 Mobile/15E148 Safari/604.1'
const MAC = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/19.0 Safari/605.1.15'
// Laisse à l'accueil le temps de s'afficher après le démarrage du moteur.
const ATTENTE_ACCUEIL_MS = 12_000

const APPUIS = 6
const ATTENTE_PAR_APPUI_MS = 5_000
// Très au-dessous d'un clic d'interface, très au-dessus du silence numérique.
const NIVEAU_AUDIBLE = 0.001

// Relève le niveau qui arrive réellement à la sortie audio : un son peut être lancé sans
// erreur et rester muet, par exemple si les bus forment une boucle. La mesure se fait dans
// le fil audio : la page, trop lente sans carte graphique, manquerait un clic de 40 ms.
function ecouterLaSortie() {
    window.niveauMaximal = 0
    window.contextesAudio = new Set()
    const mesure = `registerProcessor('sonde', class extends AudioWorkletProcessor {
        maximum = 0
        process([canaux]) {
            for (const canal of canaux) for (const valeur of canal) {
                if (Math.abs(valeur) > this.maximum * 1.1) this.port.postMessage(this.maximum = Math.abs(valeur))
            }
            return true
        }
    })`
    const module = URL.createObjectURL(new Blob([mesure], { type: 'application/javascript' }))
    const brancher = AudioNode.prototype.connect
    const sondees = new Set()
    AudioNode.prototype.connect = function (cible, ...options) {
        if (cible === this.context.destination && !sondees.has(this)) {
            sondees.add(this)
            window.contextesAudio.add(this.context)
            this.context.audioWorklet.addModule(module).then(() => {
                const sonde = new AudioWorkletNode(this.context, 'sonde')
                sonde.port.onmessage = ({ data }) => { window.niveauMaximal = Math.max(window.niveauMaximal, data) }
                brancher.call(this, sonde)
            })
        }
        return brancher.call(this, cible, ...options)
    }
}

const navigateur = await chromium.launch({
    ...(process.env.BENCH_CHROME ? { executablePath: process.env.BENCH_CHROME } : { channel: 'chrome' }),
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
    ignoreDefaultArgs: ['--mute-audio'],
})

// « Jouer », puis la validation du formulaire vide, émettent le bruitage des boutons.
async function verifierLeSon(page) {
    for (let appui = 1; appui <= APPUIS; appui++) {
        await page.keyboard.press('Enter', { delay: 150 })
        const entendu = await page.waitForFunction(seuil => window.niveauMaximal > seuil, NIVEAU_AUDIBLE,
            { timeout: ATTENTE_PAR_APPUI_MS }).catch(() => null)
        if (!entendu) continue
        console.log(`Son en sortie : niveau ${(await page.evaluate(() => window.niveauMaximal)).toFixed(4)}, appui ${appui}`)
        return
    }
    const contextes = await page.evaluate(() => [...window.contextesAudio].map(({ state, currentTime }) => ({ state, currentTime })))
    assert.fail(`Aucun son en sortie après ${APPUIS} appuis. Contextes audio : ${JSON.stringify(contextes)}`)
}

async function demarreSurOrdinateur() {
    const page = await navigateur.newPage({ viewport: { width: 1280, height: 720 }, userAgent: MAC, bypassCSP: true })
    await page.addInitScript(ecouterLaSortie)
    const erreurs = []
    page.on('pageerror', erreur => erreurs.push(erreur.message))
    page.on('console', ligne => { if (ligne.type() === 'error') erreurs.push(ligne.text()) })
    await page.goto(adresse + '/jouer')
    await page.waitForFunction(() => document.documentElement.dataset.jeu, null, { timeout: 90_000 })
    assert.equal(await page.evaluate(() => document.documentElement.dataset.jeu), 'pret', erreurs.join('\n'))
    await page.waitForTimeout(ATTENTE_ACCUEIL_MS)
    if (capture) await page.screenshot({ path: capture })
    await verifierLeSon(page)
    // Les musiques privées sont absentes hors du serveur : leur 404 est attendu.
    const inattendues = erreurs.filter(erreur => !erreur.includes('404'))
    assert.deepEqual(inattendues, [])
    await page.close()
}

async function renvoieVersPhaser(appareil, userAgent) {
    const contexte = await navigateur.newContext({ userAgent })
    // Un iPad annonce cinq points de contact ; l'émulation de Chrome, un seul.
    await contexte.addInitScript(() => Object.defineProperty(navigator, 'maxTouchPoints', { get: () => 5 }))
    const page = await contexte.newPage()
    await page.route('**/?version=phaser', route => route.fulfill({ body: 'Phaser' }))
    await page.goto(adresse + '/jouer/')
    await page.waitForURL(adresse + '/?version=phaser', { timeout: 10_000 })
    await contexte.close()
    console.log(appareil, ': version Phaser')
}

try {
    await renvoieVersPhaser('iPhone', IPHONE)
    await renvoieVersPhaser('iPad', MAC)
    await demarreSurOrdinateur()
    console.log('Ordinateur : version Godot démarrée sans erreur')
} finally {
    await navigateur.close()
}
