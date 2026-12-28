import { TOP_RESERVED_ROWS } from './constants'
import { type MapDef, mapIsBuildable, mapIsCorridor } from './maps'

// Coordonnées de dessin dans le repère du paysage (20 pixels par case).
// Le catalogue décide toujours si la place prévue est encore libre.
const sizes = {
    arch: [54,38], sphinx: [48,37], column: [21,34], ribs: [30,18], frieze: [54,19],
    lodge: [50,39], camp: [48,38], fire: [22,24], cart: [31,23], supplies: [27,18],
    mill: [44,51], well: [27,30], boat: [27,21], fence: [37,17], beacon: [15,25],
    chalet: [43,39], statue: [38,49], crystal: [25,22], shrine: [56,38], logs: [30,17],
} as const
type Motif = keyof typeof sizes
const moving = new Set<Motif>(['arch','lodge','fire','mill','boat','beacon','chalet','shrine'])
export const SCENERY_FRAMES = 16
const plans: Record<string, [Motif, number, number, boolean?][]> = {
    desert: [
        ['arch',43,1], ['frieze',125,0], ['ribs',223,1], ['frieze',301,0],
        ['column',5,104], ['sphinx',28,102], ['ribs',69,121],
    ],
    autumn: [
        ['lodge',44,0], ['supplies',122,1], ['fence',198,1], ['logs',321,1],
        ['camp',3,101], ['fire',46,115], ['cart',68,115], ['beacon',383,73],
        ['beacon',383,184], ['beacon',2,235],
    ],
    spring: [
        ['fence',54,1], ['fence',247,1], ['supplies',335,1],
        ['mill',13,80], ['well',365,87], ['cart',5,215], ['fence',362,219],
        ['beacon',23,259], ['boat',146,181], ['boat',247,134,true],
    ],
    fourche: [
        ['logs',86,1], ['statue',12,84], ['beacon',6,193],
        ['chalet',117,88], ['logs',158,115], ['beacon',189,106],
        ['chalet',216,98], ['chalet',258,84], ['crystal',318,111],
        ['crystal',118,219], ['shrine',179,211], ['crystal',252,227],
        ['statue',290,207], ['beacon',340,232], ['logs',5,254],
    ],
}

export function sceneryFor(map: MapDef) {
    const wet = new Set(map.water.map(c => c.x+','+c.y))
    if (!Object.hasOwn(plans,map.id)) return []
    return plans[map.id].flatMap(([kind,x,y,flip=false]) => {
        const [w,h] = sizes[kind]
        if (x + w > map.width*20 || y + h > map.height*20) return []
        const water = kind === 'boat'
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
