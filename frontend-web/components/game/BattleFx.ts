import type Phaser from 'phaser'

// Toute la chorégraphie est locale. Une seule couche de pixels pour la salve,
// sans texture, tween ni objet Phaser alloué par étincelle.
type Stroke = { start: number; duration: number; paint: (t: number) => void }
const TAU = Math.PI * 2
const gold = 0xffc054, white = 0xfff8d4, ice = 0x8feaff, jade = 0x62f5be
const pigments: Record<string, number> = {
    ARCHER: gold, BALLISTA: jade, MAGE: 0x9caaff, CATAPULT: 0xff7644,
    firearrow: gold, heavy: jade, frost: ice, fireball: 0xab91ff, explosion: 0xff9642,
}

export class BattleFx {
    private strokes: Stroke[] = []
    private g: Phaser.GameObjects.Graphics
    private reduced = window.matchMedia('(prefers-reduced-motion: reduce)')
    private clock = 0

    constructor(scene: Phaser.Scene) {
        this.g = scene.add.graphics().setDepth(9)
    }

    private add(duration: number, paint: Stroke['paint'], delay = 0) {
        if (this.strokes.length >= 100) this.strokes.shift()
        this.strokes.push({ start: this.clock + delay, duration, paint })
    }

    update(delta: number) {
        this.clock += delta
        if (!this.strokes.length) return
        this.g.clear()
        for (let i = this.strokes.length - 1; i >= 0; i--) {
            const stroke = this.strokes[i]
            const t = (this.clock - stroke.start) / stroke.duration
            if (t >= 1) this.strokes.splice(i, 1)
            else if (t >= 0) stroke.paint(t)
        }
    }

    private dot(x: number, y: number, color: number, size = 2, alpha = 1) {
        this.g.fillStyle(color, alpha).fillRect(Math.round(x-size/2), Math.round(y-size/2), size, size)
    }

    private ray(x: number, y: number, u: number, v: number, color: number, size: number, alpha = 1) {
        this.g.lineStyle(size, color, alpha).lineBetween(Math.round(x), Math.round(y), Math.round(u), Math.round(v))
    }

    private glint(x: number, y: number, color: number, radius: number) {
        this.ray(x-radius, y, x+radius, y, color, 1)
        this.ray(x, y-radius*1.5, x, y+radius*1.5, color, 1)
        this.dot(x, y, white, 2)
    }

    // Bords crénelés par bandes de deux pixels. Les volutes restent ajourées
    // pour que les silhouettes et les barres de vie restent lisibles.
    private puff(x: number, y: number, radius: number, color: number, alpha: number) {
        const r = Math.max(1, Math.round(radius))
        this.g.fillStyle(color, alpha)
        for (let h = 1 - r; h < r; h += 2) {
            const w = Math.round(Math.sqrt(r*r - h*h))
            this.g.fillRect(Math.round(x)-w, Math.round(y)+h, w*2, 2)
        }
    }

    promotion(x: number, y: number, type: string, level: number) {
        const c = pigments[type]
        if (this.reduced.matches) return
        this.add(850, t => {
            const height = Math.min(1, t*2.4)*54
            const a = 1-t
            // Échafaudage qui monte depuis le socle, puis se dissout.
            for (const s of [-1,1]) {
                const px = x+s*16
                this.ray(px,y,px,y-height,0xd18d4f,2,a)
                for (let h=0;h<height;h+=11) {
                    this.ray(px,y-h,px-s*7,y-h-8,0xffdb91,2,a)
                    this.dot(px,y-h,white,2,a)
                }
            }
            this.ray(x-16,y-height,x+16,y-height,c,4,a*.6)
            this.ray(x-15,y-height,x+15,y-height,white,1,a)
            for (let i=0;i<14;i++) {
                const s = i%2 ? 1 : -1
                this.dot(x+s*(4+i+12*t),y-3-Math.sin(t*Math.PI)*(5+i%5*3),0xeab779,Math.ceil(5*a),a)
                const u = (t + i*.13)%1
                this.dot(x+Math.sin(i*2+u*5)*17,y-54*u,c,2,Math.sin(u*Math.PI)*a)
            }
            if(t>.28)for(let i=0;i<level;i++)this.glint(x+(i-(level-1)/2)*10,y-49-9*t,c,Math.sin((t-.28)*4.36)*4)
        })
    }

    shot(kind: string, tier: number, x: number, y: number, tx: number, ty: number, duration: number) {
        const boulder = kind === 'CATAPULT', frost = kind === 'icebolt', spear = kind === 'BALLISTA'
        const c = frost ? ice : kind === 'castle' ? 0xff6834 : pigments[kind] ?? gold
        const dist = Math.hypot(tx-x,ty-y)
        const lift = this.reduced.matches ? 0 : boulder ? Math.min(58,dist*.5,y*.85) : 0
        this.add(duration, t => {
            const u = x+(tx-x)*t, v = y+(ty-y)*t-4*lift*t*(1-t)
            const a = Math.atan2(ty-y-4*lift*(1-2*t),tx-x)
            const dx = Math.cos(a), dy = Math.sin(a)
            const size = spear ? 17 : 10
            if (!this.reduced.matches) for(let i=1;i<=5+tier;i++) {
                const f = Math.max(0,t-i*.046)
                const ox=x+(tx-x)*f, oy=y+(ty-y)*f-4*lift*f*(1-f)
                const scatter = Math.sin(i*8+t*4)*i*.48
                this.dot(ox+dy*scatter,oy-dx*scatter,boulder && tier<3 ? 0xc49972 : c,i<4?3:2,1-i*.1)
            }
            if (boulder) {
                this.g.fillStyle(0x281e35,.36).fillEllipse(u,y+(ty-y)*t,13,5)
                this.puff(u,v,6,0x231e32,1)
                this.puff(u,v,5,tier===3?0xff6131:0x786877,1)
                this.dot(u-2,v-2,tier===3?gold:0xc2b39e,4)
                this.dot(u+Math.cos(t*10)*3,v+Math.sin(t*10)*3,white,2)
                return
            }
            this.ray(u-dx*size,v-dy*size,u,v,0x221c34,spear?5:3)
            this.ray(u-dx*size,v-dy*size,u,v,c,spear?3:1)
            for(const sign of [-1,1]) {
                const r = (frost?5:3)*sign
                this.ray(u-5*dx+dy*r,v-5*dy-dx*r,u,v,c,2)
                this.ray(u-dx*(size-4),v-dy*(size-4),u-dx*size+dy*r,v-dy*size-dx*r,frost?white:c,2)
            }
            this.dot(u,v,white,frost?4:2)
            if(tier===3)this.glint(u,v,c,4)
        })
    }

    beam(x: number, y: number, tx: number, ty: number, tier: number, enemy = false) {
        const color = enemy ? 0xbe65ff : tier===3 ? 0xe7a6ff : ice
        this.add(142,t=>{
            const a = 1-t*t
            this.ray(x,y,tx,ty,color,tier+4,.22*a)
            this.ray(x,y,tx,ty,color,tier+1,.7*a)
            this.ray(x,y,tx,ty,white,1,a)
            if(this.reduced.matches)return
            const angle=Math.atan2(ty-y,tx-x)
            for(let i=0;i<=12;i++){
                const k=(i+t)/13
                const d=(enemy ? Math.sin(i*7+Math.floor(t*4)*12) : Math.sin(k*14-t*6))*(2+tier)
                const u=x+(tx-x)*k,v=y+(ty-y)*k
                this.dot(u+Math.sin(angle)*d,v-Math.cos(angle)*d,color,2,a)
                if(i%4===0)this.dot(u,v,white,2,a)
            }
            // Le cristal projette un sceau à partir du deuxième palier.
            if (tier > 1 || enemy) {
                const n = enemy ? 5 : 6 + 2*tier
                for (let i=0; i<n; i++) {
                    const theta = i*TAU/n + t*.6
                    const radius = 4 + tier*2 + (i%2)*2
                    this.dot(x+radius*Math.cos(theta),y+radius*Math.sin(theta),i%2?white:color,2,a)
                }
            }
            this.glint(tx,ty,color,3+tier)
        })
    }

    strike(x: number, y: number, tx: number, ty: number, color: number) {
        const a = Math.atan2(ty-y,tx-x)
        this.add(155,t=>{
            for(let i=0;i<14;i++){
                const theta=a+Math.PI+1.1*(i/14+t-1)
                const r=(1-t)*13+4
                this.dot(tx+r*Math.cos(theta),ty+r*Math.sin(theta),i<10?color:white,i<10?2:3,i/14)
            }
        })
    }

    pulse(x: number, y: number, radius: number, heal: boolean) {
        const color=heal?jade:0xff7840
        this.add(520,t=>{
            const r = radius*(1-(1-t)**3)
            for(let i=0;i<56;i++){
                const a=i/56*TAU
                const px=x+r*Math.cos(a),py=y+r*Math.sin(a)
                if(i%7===0) {
                    if(heal)this.glint(px,py-6*t,color,Math.round(4*(1-t)))
                    else this.ray(px,py,x+(r+8)*Math.cos(a),y+(r+8)*Math.sin(a),gold,2,1-t)
                }
                this.dot(px,py,color,3,1-t)
            }
        })
    }

    impact(key: string, x: number, y: number, size: number, angle: number, delay = 0) {
        const blast = ['explosion','destroy','bigboom'].includes(key)
        const frost = key==='frost', arcane=key==='fireball'
        const c = pigments[key] ?? 0xff5734
        const r = size*.5
        this.add(blast?440:235,t=>{
            const a=1-t, d=r*(1-a*a)
            if(t<.32)this.glint(x,y,c,Math.min(14,Math.round(r*.55*a)))
            if(this.reduced.matches)return
            if(blast) {
                const rubble = key !== 'explosion'
                const rise = key === 'bigboom' ? 39 : rubble ? 23 : 12
                const count = key === 'bigboom' ? 12 : 8
                // Onde du projectile au sol. Les ruines projettent plutôt des
                // pierres et de la poussière, sans suggérer de dégâts de zone.
                if (!rubble) {
                    const rim = r * Math.min(1, 1.6*(1-a*a))
                    for (let i=0;i<56;i++) {
                        const theta = i*TAU/56
                        const u = x+rim*Math.cos(theta), v = y+rim*Math.sin(theta)
                        this.dot(u,v+1,0x762e37,3,a*.68)
                        this.dot(u,v,i%4?gold:white,2,a)
                    }
                }
                for(let i=0;i<count;i++){
                    const angle = i*TAU/count + .35
                    const u = x+Math.cos(angle)*d*.61
                    const v = y+Math.sin(angle)*d*.45-rise*t*(1+i%3*.38)
                    const rad = Math.min(14,r*.21)*(1+i%3*.17)*Math.sin(Math.PI*(.18+t*.82))
                    this.puff(u,v,rad,0x381e36,a*.7)
                    this.puff(u-1,v-2,rad*.82,rubble?0x846873:0xb74427,a*.87)
                    if(t<.54) {
                        this.puff(u+1,v+1,rad*.68,rubble?0xdfad7d:0xff841f,1-t*1.7)
                        this.dot(u,v,0xffef99,3,1-t*1.7)
                    }
                    const h = Math.sin(t*Math.PI)*(13+i%4*4)
                    const sx=x+Math.cos(angle)*d*.9, sy=y+Math.sin(angle)*d*.83-h
                    this.dot(sx,sy,rubble?0x372337:0x972737,rubble?5:3,a)
                    this.dot(sx,sy-1,rubble?0xce9b79:0xffef8e,2,a)
                }
            }
            const n = blast ? 13 : 7
            for(let i=0;i<n;i++){
                const theta=blast||frost||arcane?i*TAU/n:angle*Math.PI/180+Math.sin(i*7)*1.4
                const dx=Math.cos(theta),dy=Math.sin(theta),l=d*(.5+(i%4)*.16)
                const px=x+dx*l,py=y+dy*l+(blast?13*t*t:0)
                if(frost||key==='heavy')this.ray(px,py,px-dx*r*.35,py-dy*r*.35,c,2,a)
                this.dot(px,py,i%3?c:white,blast?3:2,a)
                if(arcane&&i%3===0)this.glint(px,py,c,3*a)
            }
        },delay)
    }
}
