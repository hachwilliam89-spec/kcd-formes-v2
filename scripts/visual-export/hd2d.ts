// Découpe le décor du web en éléments séparés : le sol d'un côté, chaque motif de
// l'autre. La scène 2D HD pose ces motifs debout sur un vrai relief.
import { paintLandscape, paintCanopy } from '@/components/game/landscape'
import { paintScenery } from '@/components/game/sceneryArt'
import { SCENERY_FRAMES, type Scenery } from '@/components/game/scenery'
import { paintPortal, FORT_HEIGHT, FORT_WIDTH, PORTAL_FRAMES } from '@/components/game/castles'
import { buildMapDef } from '@/components/game/maps'

type Motif = { image: string; x: number; y: number; flip: boolean; frames: number; kind: string }

const CANOPY_KIND: Record<string, number> = { spring: 0, prairie: 0, autumn: 1, desert: 2, snow: 3 }
const TREE_WIDTH = 32
const TREE_HEIGHT = 40
const WALL_SIZE = 160

function canvas(width: number, height: number) {
    const element = document.createElement('canvas')
    element.width = width
    element.height = height
    const context = element.getContext('2d')
    if (!context) throw new Error('Canvas 2D indisponible')
    return { element, context }
}

function paintTree(kind: number, seed: number) {
    const { element, context } = canvas(TREE_WIDTH, TREE_HEIGHT)
    context.fillStyle = '#352238'
    context.fillRect(14, 20, 5, 20)
    context.fillStyle = '#995039'
    context.fillRect(15, 21, 2, 18)
    paintCanopy(context, kind, seed)
    return element.toDataURL()
}

function paintStrip(prop: Scenery) {
    const width = prop.w * 2
    const frames = prop.kind === 'tree' ? 1 : SCENERY_FRAMES
    const { element, context } = canvas(width * frames, prop.h * 2)
    for (let frame = 0; frame < frames; frame++) {
        context.save()
        context.translate(frame * width, 0)
        paintScenery(context, prop, frame)
        context.restore()
    }
    return { image: element.toDataURL(), frames }
}

/** Strates de grès des parois. Le raccord est exact sur les quatre bords. */
function paintWall() {
    const { element, context } = canvas(WALL_SIZE, WALL_SIZE)
    const layers = ['#8a4a3b', '#a25f40', '#b87347', '#cb8850', '#a8623f', '#94523d']
    const courseHeight = 20
    const box = (x: number, y: number, width: number, height: number, color: string) => {
        context.fillStyle = color
        for (const offset of [0, -WALL_SIZE]) context.fillRect(x + offset, y, width, height)
    }
    for (let course = 0; course < WALL_SIZE / courseHeight; course++) {
        const y = course * courseHeight
        box(0, y, WALL_SIZE, courseHeight, '#56303a')
        for (let block = 0; block < 4; block++) {
            const seed = (course * 7 + block * 11) % 13
            const x = block * 40 + (course % 2) * 20
            const color = layers[(course + seed) % layers.length]
            box(x, y + 2, 38, courseHeight - 2, color)
            box(x, y + 2, 38, 2, '#e0a566')
            box(x, y + 4, 2, courseHeight - 6, '#c98a55')
            box(x + 2, y + courseHeight - 4, 36, 4, '#70403a')
            if (seed % 3 === 0) {
                box(x + 10 + seed, y + 8, 8, 2, '#70403a')
                box(x + 14 + seed, y + 10, 2, 4, '#70403a')
            }
        }
    }
    return element.toDataURL()
}

function exportMap() {
    const layout = window.__CATALOG__.maps.find((map: { id: string }) => map.id === window.__MAP__)
    const map = buildMapDef(layout)
    const images: Record<string, string> = {}
    const motifs: Motif[] = []
    const ground = canvas(map.width * 40, map.height * 40)
    const canopy = CANOPY_KIND[map.biome]
    // Coordonnées en cases, au pied du motif.
    paintLandscape(ground.context, map, (x, y, kind, seed) => {
        const key = `arbre-${seed % 6}`
        images[key] ??= paintTree(kind, seed)
        motifs.push({ image: key, x: x / 20, y: y / 20, flip: false, frames: 1, kind: 'tree' })
    }, (prop) => {
        const tree = prop.kind === 'tree'
        const key = tree ? `arbre-${Math.round(prop.x + prop.y) % 6}` : prop.kind
        let frames = 1
        if (tree) images[key] ??= paintTree(canopy, prop.x * 97 + prop.y * 161)
        else {
            const strip = paintStrip(prop)
            images[key] ??= strip.image
            frames = strip.frames
        }
        motifs.push({
            image: key, x: (prop.x + prop.w / 2) / 20, y: (prop.y + prop.h) / 20,
            flip: prop.flip, frames, kind: prop.kind,
        })
    })
    const portal = canvas(FORT_WIDTH * 8, FORT_HEIGHT * Math.ceil(PORTAL_FRAMES / 8))
    for (let frame = 0; frame < PORTAL_FRAMES; frame++) {
        portal.context.save()
        portal.context.translate((frame % 8) * FORT_WIDTH, Math.floor(frame / 8) * FORT_HEIGHT)
        paintPortal(portal.context, map.id, frame / PORTAL_FRAMES)
        portal.context.restore()
    }
    return { layout, motifs, images: { ...images, sol: ground.element.toDataURL(), portail: portal.element.toDataURL(), paroi: paintWall() } }
}

declare global {
    interface Window { __CATALOG__: { maps: never[] }; __MAP__: string; __hd2d: ReturnType<typeof exportMap> }
}
window.__hd2d = exportMap()
