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
/** Couleurs réservées aux troncs peints dans le sol par landscape.ts. */
const TRUNK_COLORS = new Set(['#352238', '#935538', '#48273e', '#5d3839'])

type WallStyle = { layers: string[]; joint: string; light: string; edge: string; shade: string; patch: string[] }
/** Pierre des parois, puis mousse, feuilles ou givre pris dans les joints. */
const WALLS: Record<string, WallStyle> = {
    desert: {
        layers: ['#8a4a3b', '#a25f40', '#b87347', '#cb8850', '#a8623f', '#94523d'],
        joint: '#56303a', light: '#e0a566', edge: '#c98a55', shade: '#70403a', patch: [],
    },
    spring: {
        layers: ['#6d6a68', '#7b7770', '#8a8578', '#99927f', '#77746e', '#66656a'],
        joint: '#3b3f46', light: '#b9b197', edge: '#a19a86', shade: '#50525a', patch: ['#406e48', '#52834b', '#70a154'],
    },
    autumn: {
        layers: ['#5d444a', '#6b4d4e', '#7a5853', '#886458', '#654a4c', '#573f48'],
        joint: '#352735', light: '#ab8468', edge: '#94705f', shade: '#453240', patch: ['#985e35', '#b97638', '#d45323'],
    },
    snow: {
        layers: ['#53648a', '#5f7398', '#6d84a8', '#7c95b6', '#596b91', '#4c5b80'],
        joint: '#303a5c', light: '#b4d0e2', edge: '#90adc9', shade: '#3e4b72', patch: ['#bddce4', '#e5f4ed', '#96bad2'],
    },
}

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

/**
 * Le web peint les troncs dans le sol et pose seulement les couronnes à part. Ici
 * l'arbre entier est debout : sans ce filtre, un tronc nu resterait couché dessous.
 */
function withoutTrunks(context: CanvasRenderingContext2D) {
    const fillRect = context.fillRect.bind(context)
    let skipped = 0
    context.fillRect = (x, y, width, height) => {
        if (TRUNK_COLORS.has(String(context.fillStyle))) skipped++
        else fillRect(x, y, width, height)
    }
    return () => skipped
}

/** Assises de pierre des parois. Le raccord est exact sur les quatre bords. */
function paintWall(biome: string) {
    const { element, context } = canvas(WALL_SIZE, WALL_SIZE)
    const { layers, joint, light, edge, shade, patch } = WALLS[biome] ?? WALLS.spring
    const courseHeight = 20
    const box = (x: number, y: number, width: number, height: number, color: string) => {
        context.fillStyle = color
        for (const offset of [0, -WALL_SIZE]) context.fillRect(x + offset, y, width, height)
    }
    for (let course = 0; course < WALL_SIZE / courseHeight; course++) {
        const y = course * courseHeight
        box(0, y, WALL_SIZE, courseHeight, joint)
        for (let block = 0; block < 4; block++) {
            const seed = (course * 7 + block * 11) % 13
            const x = block * 40 + (course % 2) * 20
            const color = layers[(course + seed) % layers.length]
            box(x, y + 2, 38, courseHeight - 2, color)
            box(x, y + 2, 38, 2, light)
            box(x, y + 4, 2, courseHeight - 6, edge)
            box(x + 2, y + courseHeight - 4, 36, 4, shade)
            if (seed % 3 === 0) {
                box(x + 10 + seed, y + 8, 8, 2, shade)
                box(x + 14 + seed, y + 10, 2, 4, shade)
            }
            if (patch.length > 0 && seed % 2 === 0) {
                box(x + seed, y, 18, 4, patch[0])
                box(x + seed + 2, y, 12, 2, patch[2])
                box(x + seed + 4, y + 4, 4, 2 + (seed % 3) * 2, patch[1])
                box(x + seed + 12, y + 4, 2, 4, patch[0])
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
    const skippedTrunks = withoutTrunks(ground.context)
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
    if (motifs.some((motif) => motif.kind === 'tree') && skippedTrunks() === 0) {
        throw new Error('Les couleurs des troncs ont changé dans landscape.ts : mettre à jour TRUNK_COLORS')
    }
    const portal = canvas(FORT_WIDTH * 8, FORT_HEIGHT * Math.ceil(PORTAL_FRAMES / 8))
    for (let frame = 0; frame < PORTAL_FRAMES; frame++) {
        portal.context.save()
        portal.context.translate((frame % 8) * FORT_WIDTH, Math.floor(frame / 8) * FORT_HEIGHT)
        paintPortal(portal.context, map.id, frame / PORTAL_FRAMES)
        portal.context.restore()
    }
    return { layout, motifs, images: { ...images, sol: ground.element.toDataURL(), portail: portal.element.toDataURL(), paroi: paintWall(map.biome) } }
}

declare global {
    interface Window { __CATALOG__: { maps: never[] }; __MAP__: string; __hd2d: ReturnType<typeof exportMap> }
}
window.__hd2d = exportMap()
