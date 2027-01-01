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

const navigateur = await chromium.launch({
    ...(process.env.BENCH_CHROME ? { executablePath: process.env.BENCH_CHROME } : { channel: 'chrome' }),
    args: ['--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'],
})

async function demarreSurOrdinateur() {
    const page = await navigateur.newPage({ viewport: { width: 1280, height: 720 }, userAgent: MAC })
    const erreurs = []
    page.on('pageerror', erreur => erreurs.push(erreur.message))
    page.on('console', ligne => { if (ligne.type() === 'error') erreurs.push(ligne.text()) })
    await page.goto(adresse + '/jouer')
    await page.waitForFunction(() => document.documentElement.dataset.jeu, null, { timeout: 90_000 })
    assert.equal(await page.evaluate(() => document.documentElement.dataset.jeu), 'pret', erreurs.join('\n'))
    await page.waitForTimeout(ATTENTE_ACCUEIL_MS)
    if (capture) await page.screenshot({ path: capture })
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
