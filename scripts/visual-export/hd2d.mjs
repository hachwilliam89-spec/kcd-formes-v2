#!/usr/bin/env node
// Prépare les visuels de la scène témoin 2D HD à partir du code de dessin du web :
// motifs du décor et portail. Le sol et les falaises sont peints à part, par
// peindre-terrain.mjs, sur la forme exacte du relief. Tout est dessiné par le dépôt, sans
// sprite sous licence, donc le résultat est versionné dans client-godot/visuals/hd2d/.
//
// Usage : node scripts/visual-export/hd2d.mjs [--map desert] [--api URL | --catalog fichier.json]
import { build } from 'esbuild'
import { chromium } from 'playwright-core'
import fs from 'node:fs'
import path from 'node:path'
import { parseArgs } from 'node:util'
import { fileURLToPath } from 'node:url'
import { CATALOG_OPTIONS, loadCatalog, catalogScript, NEXT_ENV_DEFINE } from '../lib/catalog.mjs'

const here = path.dirname(fileURLToPath(import.meta.url))
const root = path.resolve(here, '../..')
const front = path.join(root, 'frontend-web')
const { values: options } = parseArgs({ options: { map: { type: 'string', default: 'desert' }, ...CATALOG_OPTIONS } })

// Marquer tous les motifs comme animés les retire du sol : landscape.ts les confie
// alors à son rappel, sans qu'on ait à modifier le code du jeu.
const motifsSepares = {
    name: 'motifs-separes',
    setup(builder) {
        builder.onResolve({ filter: /^\.\/scenery$/ }, ({ importer }) =>
            importer.endsWith('landscape.ts') ? { path: 'motifs-separes', namespace: 'hd2d' } : undefined)
        builder.onLoad({ filter: /.*/, namespace: 'hd2d' }, () => ({
            contents: `import { sceneryFor as source } from '@/components/game/scenery'
                export const sceneryFor = (map) => source(map).map((prop) => ({ ...prop, animated: true }))`,
            loader: 'js', resolveDir: front,
        }))
    },
}
const bundle = await build({
    entryPoints: [path.join(here, 'hd2d.ts')], bundle: true, write: false,
    alias: { '@': front }, plugins: [motifsSepares], target: 'es2022', define: NEXT_ENV_DEFINE,
})
const catalogue = await loadCatalog(options)
if (!catalogue.maps.some((map) => map.id === options.map)) throw new Error(`Carte inconnue : ${options.map}`)

const browser = await chromium.launch(process.env.BENCH_CHROME
    ? { executablePath: process.env.BENCH_CHROME } : { channel: 'chrome' })
try {
    const page = await browser.newPage()
    await page.evaluate(`${catalogScript(catalogue)} window.__MAP__ = ${JSON.stringify(options.map)}`)
    await page.evaluate(bundle.outputFiles[0].text)
    const { layout, motifs, images } = await page.evaluate(() => window.__hd2d)
    const destination = path.join(root, 'client-godot/visuals/hd2d', options.map)
    fs.mkdirSync(destination, { recursive: true })
    for (const [nom, image] of Object.entries(images)) {
        if (nom === 'sol' || nom === 'paroi') continue
        fs.writeFileSync(path.join(destination, `${nom}.png`), Buffer.from(image.split(',')[1], 'base64'))
    }
    fs.writeFileSync(path.join(destination, 'decor.json'), JSON.stringify({ disposition: layout, motifs }, null, 1))
    console.log(`${options.map} : ${motifs.length} motifs, ${Object.keys(images).length} images`)
} finally {
    await browser.close()
}
