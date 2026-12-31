// Exécuter depuis la racine. Chrome applique la cascade entière, y compris
// les dernières requêtes média qui changent la place des envois du duel.
import { readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { chromium } from 'playwright-core'

const formats = JSON.parse(readFileSync('client-godot/tests/formats-web.json', 'utf8'))
const styles = readFileSync('frontend-web/app/battle.css', 'utf8')
const navigateur = await chromium.launch(process.env.BENCH_CHROME
    ? { executablePath: process.env.BENCH_CHROME }
    : { channel: 'chrome' })
try {
    const page = await navigateur.newPage({ offline: true })
    await page.route('**/*', requete => requete.abort())
    await page.setContent('<div class="battle-hud hud-coop"></div><div class="battle-hud hud-versus"></div>')
    await page.addStyleTag({ content: styles })
    for (const format of Object.values(formats)) {
        for (const [width, height] of format.tailles) {
            await page.setViewportSize({ width, height })
            for (const mode of ['coop', 'versus']) {
                const grille = await page.locator('.hud-' + mode).evaluate(element =>
                    getComputedStyle(element).gridTemplateAreas.split('"').filter(ligne => ligne.trim()).join(' / '))
                assert.equal(grille, format[mode], mode + ' ' + width + ' × ' + height)
            }
        }
    }
    console.log('Grilles coop et versus conformes à battle.css')
} finally {
    await navigateur.close()
}
