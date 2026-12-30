import { mkdirSync, writeFileSync } from 'node:fs'
import { registerHooks } from 'node:module'
import { join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { brushes, sheet } from '../pixel.mjs'

const sources = new URL('../../frontend-web/components/home/', import.meta.url)
const sortie = fileURLToPath(new URL('../../client-godot/assets/accueil/', import.meta.url))
const cadence = 25
const periodeSalves = 13
const periodeDragon = 24
const colonnes = 10

// Ces deux imports locaux sont normalement résolus par Next.js. Node charge
// directement le TypeScript pour enregistrer l’animation originale hors navigateur.
const importation = registerHooks({
    resolve(specifier, context, suivant) {
        const importLocal = context.parentURL?.startsWith(sources.href)
            && ['./awakening', './skyDragon'].includes(specifier)
        const module = suivant(importLocal ? specifier + '.ts' : specifier, context)
        return module.url.startsWith(sources.href) && module.url.endsWith('.ts')
            ? { ...module, format: 'module-typescript' }
            : module
    },
})
const { createAwakening } = await import(new URL('awakening.ts', sources))
const { lands } = await import(new URL('warScene.ts', sources))
importation.deregister()

// L’original dessine le dragon dans un petit canevas pixel art, puis le déplace
// et le fait pivoter sur le panorama. On capture le sprite et sa transformation.
function surface() {
    const toile = { width: 0, height: 0, pixels: null, degrades: [] }
    let decalageX = 0, decalageY = 0
    let pinceau
    const contexte = {
        fillStyle: '#000000',
        translate(x, y) {
            decalageX += x
            decalageY += y
        },
        clearRect(x, y, largeur, hauteur) {
            if (x + decalageX !== 0 || y + decalageY !== 0
                || largeur !== toile.width || hauteur !== toile.height) {
                throw new Error('Effacement partiel non prévu dans la cinématique.')
            }
            toile.pixels?.pixels.fill(0)
        },
        createRadialGradient(x, y, rayonInitial, centreX, centreY, rayonFinal) {
            if (x !== centreX || y !== centreY || rayonInitial !== 0
                || centreX * 2 !== toile.width || centreY * 2 !== toile.height || rayonFinal !== centreX) {
                throw new Error('Le halo de la cinématique doit rester centré.')
            }
            return { addColorStop: (position, couleur) => toile.degrades.push([position, couleur]) }
        },
        fillRect(x, y, largeur, hauteur) {
            if (typeof this.fillStyle !== 'string') return // Le halo est enregistré sous forme de dégradé.
            toile.pixels ??= sheet(toile.width, toile.height)
            pinceau ??= brushes(toile.width, toile.height, { atlas: toile.pixels, offset: 1 })
            pinceau.box(x + decalageX, y + decalageY, largeur, hauteur, this.fillStyle.slice(1))
        },
    }
    toile.getContext = () => contexte
    return toile
}

const palette = new Map()
const salves = []
const positions = []
const dragons = []
let trace = []
let pose = null
let halo = []
const pile = []
const contexte = {
    x: 0, y: 0, angle: 0, globalAlpha: 1, fillStyle: '#000000',
    save() {
        pile.push({ x: this.x, y: this.y, angle: this.angle, globalAlpha: this.globalAlpha, fillStyle: this.fillStyle })
    },
    restore() {
        Object.assign(this, pile.pop())
    },
    translate(x, y) {
        this.x += x
        this.y += y
    },
    rotate(angle) {
        this.angle += angle
    },
    fillRect(x, y, largeur, hauteur) {
        if (!palette.has(this.fillStyle)) palette.set(this.fillStyle, palette.size)
        trace.push([x, y, largeur, hauteur, palette.get(this.fillStyle), Math.round(this.globalAlpha * 255)])
    },
    drawImage(toile, x, y, largeur, hauteur) {
        if (!toile.pixels) {
            halo = toile.degrades
            trace.push([x, y, largeur, hauteur, -1, Math.round(this.globalAlpha * 255)])
            return
        }
        pose = [dragons.length, this.x, this.y, this.angle, x, y, largeur, hauteur]
        dragons.push({ largeur: toile.width, hauteur: toile.height,
            pixels: Buffer.from(toile.pixels.pixels), pas: toile.pixels.stride })
    },
}

globalThis.document = {
    createElement(type) {
        if (type !== 'canvas') throw new Error(`Élément imprévu : ${type}`)
        return surface()
    },
}
const jouer = createAwakening(contexte, lands)
for (let image = 0; image < cadence * periodeDragon; image++) {
    trace = []
    pose = null
    jouer(image / cadence)
    if (image < cadence * periodeSalves) salves.push(trace)
    positions.push(pose)
}
delete globalThis.document

if (!dragons.length || !halo.length || !salves.some(image => image.length > 0) || pile.length !== 0) {
    throw new Error('La source web ne fournit pas une cinématique complète.')
}

const { largeur, hauteur } = dragons[0]
const planche = sheet(largeur * colonnes, hauteur * Math.ceil(dragons.length / colonnes))
for (const [index, image] of dragons.entries()) {
    const x = (index % colonnes) * largeur
    const y = Math.floor(index / colonnes) * hauteur
    for (let ligne = 0; ligne < hauteur; ligne++) {
        const debut = ligne * image.pas + 1
        const destination = (y + ligne) * planche.stride + x * 4 + 1
        image.pixels.copy(planche.pixels, destination, debut, debut + largeur * 4)
    }
}

mkdirSync(sortie, { recursive: true })
planche.save(join(sortie, 'cinematique-dragon.png'))
writeFileSync(join(sortie, 'cinematique.json'), JSON.stringify({
    cadence, palette: [...palette.keys()], halo, salves,
    dragon: { largeur, hauteur, colonnes, positions },
}))
console.log(`Cinématique web : ${salves.length} images de salves et ${dragons.length} poses du dragon.`)
