import type Phaser from 'phaser'
import { actors, enemyKey, firstAttack } from './siege'

const { PI, sin, cos, atan2, hypot, round, min, max } = Math
const actor = actors.BOSS_WARLORD
const unit = actor.display / actor.size
const key = 'dragon-souffle'
const count = 48
const step = PI*2/count
const rootX = 77, rootY = 84
const lengths = [22,33,45]

// Colonne et rangée de la pose d'attaque dont on garde le corps et la tête.
export function dragonBody() {
    const frame = firstAttack('BOSS_WARLORD')+5
    return [frame%actor.columns,Math.floor(frame/actor.columns)]
}

// Repère du cou dans la planche d'origine. Une seule pose détermine
// le dessin de la mâchoire et le départ du jet, y compris en miroir.
export function dragonPose(index:number) {
    const angle = index%count*step
    const length = lengths[Math.floor(index/count)]
    const x = rootX + length*cos(angle), y = rootY + length*sin(angle)
    return {angle,x,y,dx:(x-72)*unit,dy:(y-72)*unit}
}

export function aimDragon(dx:number,dy:number,left:boolean,pose:number,previous?:number) {
    const u = (left ? -dx : dx)/unit + 72-rootX, v = dy/unit + 72-rootY
    const target = atan2(v,u)
    const start = -PI/3
    const windup = min(1,max(0,(pose-3)/2))
    const recoil = min(1,max(0,(pose-8.8)/2.1))
    const turn = (a:number)=>atan2(sin(a),cos(a))
    let angle = start+turn(target-start)*windup
    angle += turn(.24-angle)*recoil
    // En changement de cible le cou parcourt le chemin le plus court.
    if(previous!==undefined) {
        const last = previous%count*step
        angle = last+max(-step*4,min(step*4,turn(angle-last)))
    }
    const distance = hypot(u,v)
    const size = distance<40 ? 0 : distance<56 ? 1 : 2
    const index = (round(angle/step)%count+count)%count + size*count
    const {dx:x,dy:y} = dragonPose(index)
    return {index,dx:left ? -x : x,dy:y,angle:left ? PI-angle : angle}
}

// Une fois par partie, assembler les poses sur une planche partagée.
// Les ailes et les pattes restent en place, le cou et la tête sont articulés.
export function prepareDragon(textures:Phaser.Textures.TextureManager) {
    if(textures.exists(key))return
    const source = textures.get('enemy-'+enemyKey('BOSS_WARLORD',1)).getSourceImage() as HTMLImageElement
    const atlas = document.createElement('canvas')
    const n = actor.size
    const [column,row] = dragonBody()
    atlas.width = atlas.height = n*12
    const g = atlas.getContext('2d')!
    g.imageSmoothingEnabled = false
    for(let i=0;i<count*lengths.length;i++){
        const {x,y,angle} = dragonPose(i)
        g.save()
        g.translate(i%12*n,Math.floor(i/12)*n)
        g.beginPath()
        g.rect(0,0,n,n)
        g.clip()
        g.drawImage(source,column*n,row*n,n,n,0,0,n,n)
        // Détourage le long du bord de l'aile et du brassard.
        g.save()
        g.beginPath()
        g.moveTo(84,71)
        for(const [a,b] of [[92,75],[101,75],[107,73],[120,73],[144,76],[144,106],[100,106],[96,101],[87,101],[83,94],[85,87]])g.lineTo(a,b)
        g.closePath()
        g.clip()
        g.clearRect(0,0,n,n)
        g.restore()
        const jawX = x-15*cos(angle), jawY = y-15*sin(angle)
        const bend = 5+max(0,-cos(angle))*10
        // Des rangées d'écailles suivent la courbure. La face supérieure
        // reste éclairée même lorsque le dragon regarde derrière lui.
        const palette=['#130f29','#29244b','#1c3761','#215689','#2485a5','#6ed2c3']
        const collar=['#301324','#742919','#ba491a','#f99b19','#ffdc5d','#fff8c4']
        for(let j=0;j<=10;j++){
            const t=j/10
            const a=round(rootX+(jawX-rootX)*t)
            const b=round(rootY+(jawY-rootY)*t-sin(t*PI)*bend)
            const r=round(11-3*t)
            for(let h=-r;h<=r;h++){
                const w=round(Math.sqrt(r*r-h*h))
                for(let l=-w;l<=w;l++){
                    const d=l*l+h*h
                    const shine=sin(h*2.7+j+l*.65)*.65
                    const tone=d>(r-1)**2 ? 0 : min(5,max(1,round(3-h/r*1.9-d/(r*r)+shine)))
                    g.fillStyle=(j===2 || j===7 ? collar : palette)[tone]
                    g.fillRect(a+l,b+h,1,1)
                }
            }
        }
        // La gueule ouverte de la pose de feu pivote autour de la commissure.
        g.translate(x,y)
        g.rotate(angle)
        if(cos(angle)<-0.001)g.scale(1,-1)
        g.rotate(-.16)
        g.beginPath()
        g.moveTo(-40,-24)
        for(const [a,b] of [[-31,-17],[-12,-17],[0,-14],[8,-7],[6,-4],[0,-4],[-3,0],[-1,4],[-1,10],[-9,5],[-25,3],[-19,-2],[-38,-10]])g.lineTo(a,b)
        g.closePath()
        g.clip()
        g.drawImage(source,column*n,row*n,n,n,-124,-94,n,n)
        g.restore()
    }
    const texture = textures.addCanvas(key,atlas)!
    for(let i=0;i<count*lengths.length;i++)texture.add(i,0,i%12*n,Math.floor(i/12)*n,n,n)
}

export function poseDragon(sprite:Phaser.GameObjects.Sprite,tx:number,ty:number,pose:number) {
    const previous=sprite.getData('jaw')
    const last=previous?.left===sprite.flipX ? previous.index : undefined
    const aim = aimDragon(tx-sprite.x,ty-sprite.y,sprite.flipX,pose,last)
    sprite.setTexture(key,aim.index)
    sprite.setData('jaw',{...aim,left:sprite.flipX})
}
