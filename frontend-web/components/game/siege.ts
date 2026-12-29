import atlas from './bestiary.json'

export type Siege = {
    enemyId:string; type:string; x:number; y:number; tx:number; ty:number
    kind:'CONTACT'|'RAY'|'BURST'|'AURA'; radius:number
}
export function siegeStyle(hit:Siege) {
    if(hit.kind==='AURA')return 'aura'
    if(hit.kind==='BURST')return 'burst'
    if(hit.kind==='RAY'){
        if(hit.type==='TROLL')return 'fault'
        if(hit.type==='CHARIOT')return 'frost'
        return 'boss'
    }
    switch(hit.type){
        case 'TROLL':return 'hammer'
        case 'SAPEUR':return 'pick'
        case 'ORC':return 'axe'
        case 'DARK_KNIGHT':return 'blade'
        default:return 'slash'
    }
}

type Actor = (typeof atlas.types)['GOBLIN']
export const actors: Record<string, Actor> = atlas.types
export const firstAttack = (type: string) => actors[type].walk + actors[type].death
export const enemyFrames = (type: string) => firstAttack(type) + actors[type].attack
export const enemyKey = (type: string, variant: number) => variant ? type + '-' + variant : type
export const enemyTexture = (type: string, variant = 0) => '/bestiary/' + enemyKey(type, variant) + '.png'

// L'identifiant aléatoire du serveur est commun aux deux joueurs, même après reconnexion.
export function variantFor(type: string, id: string) {
    if (type === 'BOSS_WARLORD') return 0
    const count = actors[type].origins.length
    if (count === 1) return 0
    let seed = 0
    for (const c of id) seed = (Math.imul(seed, 31) + c.charCodeAt(0)) >>> 0
    return seed % count
}

// Les deux axes sont exprimés relativement au centre du sprite.
export function socket(type: string, frame: number, left: boolean, variant = 0) {
    const actor = actors[type]
    const origins = actor.origins[variant]
    const [x,y] = origins[frame - firstAttack(type)] ?? origins[0]
    const unit = actor.display / actor.size
    return { dx: (left ? -1 : 1) * (x - actor.size/2) * unit, dy: (y - actor.size/2) * unit }
}

export function levitation(time: number, reduced: boolean) {
    const wave = reduced ? 0 : Math.sin(time * Math.PI / 880)
    return { lift: 12 + wave * 4, shadow: 1 - wave * .19 }
}

// La marche suit les coordonnées au sol, indépendamment du vol, de la
// pose de frappe et des petits écarts d'interpolation sur une voie verticale.
export function travelLeft(dx:number,previous:boolean) {
    return Math.abs(dx)<.001 ? previous : dx<0
}

export function combatStep(walkLeft:boolean,dx:number,pose:number,dragon:boolean,contact=false) {
    const behind = Math.abs(dx)>2 && (dx<0)!==walkLeft
    // Le dragon peut regarder par-dessus son épaule. Les autres prennent
    // appui avant de frapper derrière eux et repartent dès la récupération.
    const brace = !dragon && behind && (contact || (pose>=1 && pose<8))
    return { left:brace ? !walkLeft : walkLeft, brace }
}
