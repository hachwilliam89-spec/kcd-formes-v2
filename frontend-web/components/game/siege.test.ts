import { strike } from './strikes'
import { expect, it } from 'vitest'
import { actors, levitation, type Siege, siegeStyle, socket, firstAttack, variantFor, enemyTexture } from './siege'

const ray: Siege = {enemyId:'a', type:'TROLL', x:3, y:4, tx:5, ty:4, radius:0, kind:'RAY'}

it('distingue la fracture à distance, le coup contre un mur et le souffle glacé', () => {
    expect(siegeStyle(ray)).toBe('fault')
    expect(siegeStyle({...ray,kind:'CONTACT'})).toBe('hammer')
    expect(siegeStyle({...ray,type:'CHARIOT'})).toBe('frost')
})
it('ne transforme pas les victimes du séisme du boss en tirs de rayon', () => {
    const boss = {...ray,type:'BOSS_WARLORD'}
    expect(siegeStyle(boss)).toBe('boss')
    expect(siegeStyle({...boss,kind:'BURST'})).toBe('burst')
    expect(siegeStyle({...boss,kind:'AURA'})).toBe('aura')
})
it('suit la paume et le marteau dans les deux sens sans inverser la hauteur', () => {
    for(const type of ['CHARIOT','TROLL']){
        const right=socket(type,firstAttack(type),false)
        const left=socket(type,firstAttack(type),true)
        expect(left.dx).toBe(-right.dx)
        expect(left.dy).toBe(right.dy)
        expect(right.dx).toBeGreaterThan(0)
        expect(socket(type,firstAttack(type)+7,false)).not.toEqual(right)
    }
})

it('répartit les chevaliers entre quatre armes avec ou sans casque et conserve le choix par identifiant', () => {
    const ids = Array.from({ length: 64 }, (_, i) => '20db13a1-b37b-4c62-9c2a-' + i.toString(16).padStart(12, '0'))
    const appearances = ids.map(id => variantFor('DARK_KNIGHT', id))
    expect(new Set(appearances)).toEqual(new Set([0,1,2,3,4,5,6,7]))
    expect(ids.reverse().map(id => variantFor('DARK_KNIGHT', id))).toEqual(appearances.reverse())
    expect(new Set(appearances.map(v => enemyTexture('DARK_KNIGHT', v))).size).toBe(8)
    expect(ids.every(id => variantFor('BOSS_WARLORD', id) === 0)).toBe(true)
})

it('fait suivre les impacts aux quatre armes pendant toute la frappe, avec ou sans casque', () => {
    const type = 'DARK_KNIGHT'
    const actor = actors[type]
    const paths = actor.origins.map((origins, variant) => {
        expect(origins).toHaveLength(actor.attack)
        return origins.map((_, i) => {
            const frame = firstAttack(type) + i
            const {dx, dy} = socket(type, frame, false, variant)
            expect(Math.max(Math.abs(dx), Math.abs(dy))).toBeLessThanOrEqual(actor.display / 2)
            expect(socket(type, frame, true, variant)).toEqual({dx: -dx, dy})
            return [dx, dy]
        })
    })
    expect(new Set(paths.map(path => JSON.stringify(path))).size).toBe(4)
    expect(paths.slice(4)).toEqual(paths.slice(0,4))
})

it.each(['GOBLIN','ORC','SAPEUR','TROLL','CHARIOT'])('conserve les huit équipements et les points de frappe de %s', type => {
    const actor = actors[type]
    const variants = Array.from({length: 32}, (_, i) => variantFor(type, 'troupe-' + i))
    expect(new Set(variants).size).toBe(8)
    for (const variant of variants) {
        expect(actor.origins[variant]).toHaveLength(12)
        for (let i=0; i<12; i++) {
            const frame = firstAttack(type)+i
            const {dx,dy} = socket(type,frame,false,variant)
            expect(socket(type,frame,true,variant)).toEqual({dx:-dx,dy})
            expect(Math.max(Math.abs(dx),Math.abs(dy))).toBeLessThan(actor.display/2)
        }
    }
})


it.each(['GOBLIN','ORC','SAPEUR','TROLL','CHARIOT'])('distingue les quatre impacts de %s, sans effet pendant la préparation', type => {
    const effects = Array.from({length: 4}, (_, weapon) => {
        const points: number[][] = []
        const paint = (frame: number) => strike(type, weapon, frame, 0, 0, 40, 4, .6, false, (...pixel) => points.push(pixel))
        paint(1)
        expect(points).toHaveLength(0)
        paint(8)
        expect(points.length).toBeGreaterThan(0)
        expect(points.flat().every(Number.isFinite)).toBe(true)
        return JSON.stringify(points)
    })
    expect(new Set(effects).size).toBe(4)
})

it('sépare le vol des cristaux du soulèvement progressif du sol', () => {
    const pixels = (type:string, frame:number) => {
        const points:number[][] = []
        strike(type,0,frame,0,0,110,0,1,false,(x,y) => points.push([x,y]))
        return points
    }
    const ice = pixels('CHARIOT',6)
    expect(ice.some(([x,y]) => x>15 && x<95 && y < -18)).toBe(true)
    expect(ice.filter(([x,y]) => x>20 && x<90 && Math.abs(y)<2).length).toBeLessThan(12)
    expect(pixels('TROLL',5)).toHaveLength(0)
    const wave = pixels('TROLL',7)
    expect(wave.some(([x,y]) => x>15 && y < -9)).toBe(true)
    expect(wave.every(([x]) => x<92)).toBe(true)
    expect(pixels('TROLL',10).some(([x,y]) => x>=105 && y < -12)).toBe(true)
})

it('garde le chevalier en l’air et rétrécit son ombre au sommet du cycle', () => {
    const poses = Array.from({length: 100}, (_, i) => levitation(i*20, false))
    const [low, high] = [Math.min(...poses.map(p => p.lift)), Math.max(...poses.map(p => p.lift))]
    expect(low).toBeGreaterThanOrEqual(8)
    expect(high-low).toBeGreaterThan(6)
    expect(poses.find(p => p.lift === high)!.shadow).toBeLessThan(poses.find(p => p.lift === low)!.shadow)
    expect(levitation(0,true)).toEqual(levitation(400,true))
    expect(levitation(0,true).lift).toBeGreaterThan(8)
})

import { bossStrike, bossVariant } from './boss'

it('associe les cartes aux quatre planches et aux points de frappe des boss', () => {
    const type='BOSS_WARLORD'
    const indices=['spring','desert','autumn','fourche'].map(id=>bossVariant(id))
    expect(indices).toEqual([0,1,2,3])
    expect(actors[type].origins).toHaveLength(4)
    const effects=indices.map(v=>{
        expect(actors[type].origins[v]).toHaveLength(actors[type].attack)
        const frame=firstAttack(type)+6
        const {dx,dy}=socket(type,frame,false,v)
        expect(socket(type,frame,true,v)).toEqual({dx:-dx,dy})
        const pixels:number[][]=[]
        bossStrike(v,6,dx,dy,98,8,(...p)=>pixels.push(p))
        expect(pixels.flat().every(Number.isFinite)).toBe(true)
        expect(pixels.length).toBeGreaterThan(0)
        return JSON.stringify(pixels)
    })
    expect(new Set(effects).size).toBe(4)
})

import { aimDragon, dragonBody, dragonPose } from './dragon'
import { combatStep, travelLeft } from './siege'

it('conserve le cap en montée puis pivote au premier pas du retour',()=>{
    expect(travelLeft(.00001,true)).toBe(true)
    expect(travelLeft(.2,true)).toBe(false)
    expect(travelLeft(-.01,false)).toBe(true)
})

it('prend appui pour tirer derrière soi puis repart dans le sens de la voie',()=>{
    for(const left of [true,false]){
        const dx=left?60:-60
        expect(combatStep(left,dx,5,false)).toEqual({left:!left,brace:true})
        expect(combatStep(left,dx,9,false)).toEqual({left,brace:false})
        expect(combatStep(left,dx,9,false,true)).toEqual({left:!left,brace:true})
        expect(combatStep(left,dx,5,true)).toEqual({left,brace:false})
    }
})

it('fait partir le souffle de la gueule dans les deux sens et autour du dragon',()=>{
    for(const left of [true,false])for(const x of [-80,0,80])for(const y of [-65,80]){
        const jaw=aimDragon(x,y,left,6)
        const pose=dragonPose(jaw.index)
        expect(jaw.dx).toBe(left?-pose.dx:pose.dx)
        expect(jaw.dy).toBe(pose.dy)
        const a=Math.atan2(y-jaw.dy,x-jaw.dx)
        expect(Math.cos(a-jaw.angle)).toBeGreaterThan(.97)
        const pixels:number[][]=[]
        bossStrike(1,7,jaw.dx,jaw.dy,x,y,(...p)=>pixels.push(p),jaw.angle)
        expect(pixels[0][0]).toBeCloseTo(jaw.dx)
        expect(pixels[0][1]).toBeCloseTo(jaw.dy)
        expect(pixels.some(([u,v])=>Math.hypot(x-u,y-v)<5)).toBe(true)
    }
})

it('rentre le cou à courte portée et limite le pivot entre deux images',()=>{
    const near=aimDragon(30,10,false,6)
    const far=aimDragon(100,10,false,6)
    expect(near.dx).toBeLessThan(far.dx)
    const back=aimDragon(-100,10,false,6,far.index)
    expect(Math.cos(back.angle-far.angle)).toBeGreaterThan(.85)
})

it('prend le corps du dragon qui souffle dans la rangée d’attaque de sa planche',()=>{
    const {columns,walk,death} = actors.BOSS_WARLORD
    const [x,y] = dragonBody()
    expect(y*columns+x).toBe(walk+death+5)
})
