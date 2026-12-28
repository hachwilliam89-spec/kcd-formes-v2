import { TOP_RESERVED_ROWS } from './constants'
import { type MapDef, mapIsBuildable, mapIsCorridor } from './maps'

// Les motifs sont dessinés à la résolution des tours (40 px par case).
// Leurs points d’ancrage sont dans le repère du sol (20 unités par case).
// Le catalogue décide toujours si la place prévue est encore libre.
const sizes = {
    arch: [54,38], sphinx: [48,37], column: [21,34], ribs: [30,18], frieze: [54,19],
    lodge: [50,39], camp: [48,38], fire: [22,24], cart: [31,23], supplies: [27,18],
    mill: [44,51], well: [27,30], boat: [27,21], fence: [37,17], beacon: [15,25],
    chalet: [43,39], statue: [38,49], crystal: [25,22], shrine: [56,38], logs: [30,17],
    stall: [38,30], hay: [24,19], sheep: [21,16], ducks: [54,23], snowman: [18,25],
    marker: [20,26], pots: [23,15], obelisk: [20,48], garland: [57,26], brazier: [16,25],
    sled: [32,16], fir: [23,35], rack: [29,23], blossom: [40,22], wellIce: [27,30],
    tree: [32,38], shed: [34,29], snowShed: [34,29], hen: [21,15], banner: [16,27],
} as const
type Motif = keyof typeof sizes
const moving = new Set<Motif>([
    'arch','lodge','fire','mill','boat','beacon','chalet','shrine',
    'sheep','ducks','brazier','garland','hen','banner','blossom',
])
export const SCENERY_FRAMES = 16
const plans: Record<string, [Motif, number, number, boolean?][]> = {
    desert: [
        // Entrée de la cité, puis nécropole au premier lacet.
        ['tree',14,1], ['tree',20,8], ['obelisk',33,11], ['arch',47,10], ['column',76,14], ['pots',84,25],
        ['brazier',40,24], ['brazier',71,24], ['frieze',110,8], ['pots',140,10],
        ['ribs',185,7], ['banner',232,5], ['supplies',240,10], ['cart',257,7,true],
        ['frieze',305,8,true], ['frieze',335,7], ['column',367,1],
        ['tree',83,100], ['tree',70,105], ['tree',18,103], ['frieze',5,108], ['column',9,116], ['pots',19,129], ['sphinx',34,115],
        ['obelisk',62,103], ['brazier',58,126], ['ribs',77,128], ['pots',79,117,true],
    ],
    autumn: [
        // Relais de poste avec son marché et bivouac des archers en contrebas.
        ['tree',4,4], ['tree',66,0], ['shed',21,9], ['lodge',42,6], ['stall',76,17], ['garland',46,25],
        ['cart',33,26], ['supplies',109,8], ['fence',136,8], ['hay',157,8],
        ['hen',178,10], ['rack',223,7], ['banner',241,4], ['logs',313,8],
        ['tree',1,101], ['tree',16,101], ['tree',84,104], ['camp',3,113], ['camp',32,101,true], ['logs',29,128], ['fire',46,123],
        ['rack',61,110], ['banner',76,104], ['cart',82,124], ['supplies',64,129],
        ['tree',382,78], ['tree',383,96], ['tree',381,142], ['tree',384,149], ['tree',381,188], ['beacon',385,71], ['marker',384,118,true], ['beacon',385,178],
        ['tree',2,141], ['tree',14,137], ['tree',0,230], ['tree',2,295], ['beacon',4,226], ['logs',3,247], ['cart',2,266,true], ['marker',6,281],
    ],
    spring: [
        ['fence',54,5], ['hay',75,7], ['hen',92,10], ['fence',246,7], ['fence',264,7],
        ['sheep',284,9,true], ['shed',332,3], ['blossom',354,8],
        ['tree',1,48], ['tree',24,51], ['tree',40,83], ['lodge',9,58], ['fence',6,77], ['fence',23,81], ['hay',26,91],
        ['mill',4,94], ['sheep',31,108], ['sheep',45,102,true], ['marker',47,123],
        ['tree',381,73], ['tree',363,92], ['stall',369,84], ['cart',381,103], ['well',363,110], ['hen',382,120],
        ['blossom',361,129], ['beacon',384,65], ['garland',366,196],
        ['lodge',370,211,true], ['fence',379,233], ['blossom',362,240], ['sheep',384,264],
        ['tree',382,202], ['tree',362,225], ['tree',382,245], ['tree',4,201], ['tree',34,205], ['tree',1,227], ['tree',16,231], ['tree',20,264], ['cart',6,212], ['supplies',24,221], ['beacon',26,246], ['blossom',4,255],
        ['boat',146,181], ['boat',253,136,true], ['ducks',146,137], ['ducks',245,195,true],
    ],
    fourche: [
        ['logs',86,6], ['statue',15,95], ['fir',34,91], ['brazier',37,115],
        ['beacon',9,198], ['logs',7,251], ['sled',19,265], ['fir',27,238],
        // Deux groupes de maisons qui se font face de part et d’autre du puits.
        ['fir',103,84], ['chalet',117,88], ['snowShed',142,93], ['logs',113,116],
        ['chalet',135,114,true], ['snowman',161,117], ['sled',173,120], ['beacon',180,99],
        ['wellIce',196,105], ['fir',218,85], ['chalet',233,92,true], ['beacon',234,119],
        ['chalet',253,114], ['snowShed',276,111], ['chalet',279,83], ['logs',303,94],
        ['fir',299,109], ['fir',316,101], ['crystal',332,118],
        ['crystal',107,217], ['crystal',120,225], ['fir',146,211],
        ['statue',165,206,true], ['shrine',197,218], ['statue',239,206],
        ['brazier',188,232], ['brazier',226,232], ['crystal',211,202],
        ['fir',270,226], ['crystal',294,207], ['crystal',303,217], ['beacon',337,233],
    ],
}

export function sceneryFor(map: MapDef) {
    const wet = new Set(map.water.map(c => c.x+','+c.y))
    if (!Object.hasOwn(plans,map.id)) return []
    return plans[map.id].flatMap(([kind,x,y,flip=false]) => {
        const [pixelsWide,pixelsHigh] = sizes[kind]
        const w = pixelsWide / 2, h = pixelsHigh / 2
        if (x + w > map.width*20 || y + h > map.height*20) return []
        const water = kind === 'boat' || kind === 'ducks'
        for(let i=Math.floor(x/20); i<(x+w)/20; i++){
            for(let j=Math.floor(y/20); j<(y+h)/20; j++){
                if (mapIsCorridor(map,i,j) || (j>=TOP_RESERVED_ROWS && mapIsBuildable(map,i,j))) return []
                if (wet.has(i+','+j) !== water || map.bankCells.some(c=>c.x===i && c.y===j)) return []
            }
        }
        return [{kind,x,y,w,h,water,flip,animated:moving.has(kind)}]
    })
}

export type Scenery = ReturnType<typeof sceneryFor>[number]
