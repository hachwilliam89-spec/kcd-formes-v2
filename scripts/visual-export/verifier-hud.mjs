// Exécuter depuis la racine. Chrome applique la cascade entière, y compris
// les dernières requêtes média qui changent la place des envois du duel.
// --ecrire enregistre les mesures du solo après un changement de battle.css.
import { readFileSync, writeFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { chromium } from 'playwright-core'
import { SQUELETTE, mesurer } from './mesures-solo.mjs'

const MESURES = 'client-godot/tests/mesures-solo.json'
const formats = JSON.parse(readFileSync('client-godot/tests/formats-web.json', 'utf8'))
const mesuresSolo = JSON.parse(readFileSync(MESURES, 'utf8'))
const styles = ['fortifications', 'battle'].map(nom => readFileSync(`frontend-web/app/${nom}.css`, 'utf8')).join('\n')
const navigateur = await chromium.launch(process.env.BENCH_CHROME
    ? { executablePath: process.env.BENCH_CHROME }
    : { channel: 'chrome' })
try {
    const page = await navigateur.newPage({ offline: true })
    await page.route('**/*', requete => requete.abort())
    await page.setContent('<div class="battle-hud hud-coop"></div><div class="battle-hud hud-versus"></div>' + SQUELETTE)
    // Familles et remise à zéro posées avant battle.css sur le site : sans elles,
    // Chrome écarte les déclarations `font` et garde ses tailles par défaut.
    await page.addStyleTag({ content: ':root{--royal:serif;--ui:sans-serif}*{box-sizing:border-box;margin:0;padding:0}button{border:0}img{display:block;max-width:100%}' + styles })
    for (const format of Object.values(formats)) {
        for (const [width, height] of format.tailles) {
            await page.setViewportSize({ width, height })
            for (const mode of ['solo', 'coop', 'versus']) {
                const grille = await page.locator('.hud-' + mode).evaluate(element =>
                    getComputedStyle(element).gridTemplateAreas.split('"').filter(ligne => ligne.trim()).join(' / '))
                assert.equal(grille, format[mode], mode + ' ' + width + ' × ' + height)
            }
        }
    }
    console.log('Grilles solo, coop et versus conformes à battle.css')

    await page.locator('.hud-coop, .hud-versus').evaluateAll(elements => elements.forEach(element => element.remove()))
    for (const format of mesuresSolo) {
        const [width, height] = format.taille
        await page.setViewportSize({ width, height })
        const mesures = await page.evaluate(mesurer)
        if (process.argv.includes('--ecrire')) format.mesures = mesures
        else assert.deepEqual(mesures, format.mesures, 'solo ' + width + ' × ' + height)
    }
    if (process.argv.includes('--ecrire')) writeFileSync(MESURES, JSON.stringify(mesuresSolo, null, 2) + '\n')
    console.log('Mesures du HUD solo conformes à battle.css')
} finally {
    await navigateur.close()
}
