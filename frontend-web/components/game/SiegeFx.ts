import { strike } from './strikes'
import type Phaser from 'phaser'
import { actors, firstAttack, siegeStyle, socket, variantFor, type Siege } from './siege'

const tau = 2*Math.PI, { sin, cos, round } = Math
const light=0xfffad4, gold=0xffc457
type Link = { hit:Siege; start:number; end:number; left:boolean }
type Ring = { hit:Siege; born:number }

/** Chaque coup part de l'ennemi qui l'a réellement donné. Les coups continus
 * prolongent une seule trace par source, sans accumuler de projectiles. */
export class SiegeFx {
    private g:Phaser.GameObjects.Graphics
    private links=new Map<string,Link>()
    private rings:Ring[]=[]
    private time=0
    private dirty=false
    constructor(scene:Phaser.Scene, private cell:number) {
        this.g=scene.add.graphics().setDepth(3)
    }
    clear(){
        this.links.clear()
        this.rings=[]
        this.g.clear()
    }
    accept(hits:Siege[]){
        const pulses=new Set<string>()
        for(const hit of hits){
            const key=hit.enemyId+hit.kind
            if(hit.kind==='BURST'||hit.kind==='AURA'){
                if(!pulses.has(key)){
                    this.rings.push({hit,born:this.time})
                    pulses.add(key)
                }
                if(hit.kind==='AURA')continue
            }
            const id=hit.kind==='BURST'?key+':'+hit.tx+','+hit.ty:key
            const last=this.links.get(id)
            const same=last && last.hit.tx===hit.tx && last.hit.ty===hit.ty
            this.links.set(id,{hit,start:same?last.start:this.time,
                end:this.time+(hit.kind==='BURST'?390:actors[hit.type]?.origins.length>1 ? 12000/actors[hit.type].attackFps : 190),left:hit.tx<hit.x})
        }
    }
    update(delta:number,sprites:Map<string,Phaser.GameObjects.Sprite>,still:boolean){
        this.time+=delta
        if(this.dirty)this.g.clear()
        this.dirty=this.links.size>0 || this.rings.length>0
        if(!this.dirty)return
        for(let i=this.rings.length-1;i>=0;i--){
            const {hit,born}=this.rings[i], t=(this.time-born)/820
            if(t>=1)this.rings.splice(i,1)
            else this.ring((hit.x+.5)*this.cell,(hit.y+.5)*this.cell,hit.radius*this.cell,
                hit.kind==='AURA',still ? .4 : t,still ? .38*(1-t) : 1)
        }
        for(const [id,link] of this.links){
            const {hit,left,start,end}=link
            if(this.time>=end){this.links.delete(id);continue}
            const sprite=sprites.get(hit.enemyId)
            const tx=(hit.tx+.5)*this.cell, ty=(hit.ty+.5)*this.cell
            const u=(hit.x+.5)*this.cell,v=(hit.y+.5)*this.cell
            const elapsed=still?0:this.time-start
            const alpha=Math.min(1,(end-this.time)/60)
            const phase=elapsed/100
            const style=siegeStyle(hit)
            if(style==='burst'){
                this.burst(tx,ty,still ? .4 : elapsed/390,alpha)
                continue
            }
            if(!actors[hit.type])continue
            const startFrame=firstAttack(hit.type)
            const attacking=sprite?.anims.currentAnim?.key.endsWith('-attack')
            const frame=attacking && sprite ? Number(sprite.frame.name) : startFrame
            const variant=sprite?.getData('variant') ?? variantFor(hit.type,hit.enemyId)
            const hand=socket(hit.type,frame,left,variant)
            const x=(sprite?.x??u)+hand.dx, y=(sprite?.y??v)+hand.dy
            if(style==='void'){
                this.stream(x,y,tx,ty-4,phase,alpha)
            }else if(style==='blade'){
                const pose=frame-startFrame+(elapsed*actors[hit.type].attackFps/1000)%1
                const t=still ? .45 : (pose-4)/4
                if(t>=0 && t<1)this.knightHit(variant%4,x,y,tx,ty,t,alpha)
            }else if(attacking || !sprite){
                const actor=actors[hit.type]
                const giant=hit.type==='TROLL'||hit.type==='CHARIOT'
                const fraction=giant && sprite ? Math.min(.99,sprite.anims.accumulator/Math.max(1,sprite.anims.nextTick)) : 0
                const pose=still ? 7 : attacking ? frame-startFrame+fraction : elapsed*actor.attackFps/1000
                const rock=hit.type==='TROLL'
                // La faille part de la pose où le marteau frappe le sol.
                const point=rock && pose>=6 ? socket(hit.type,startFrame+6,left,variant) : hand
                const sx=(sprite?.x??u)+point.dx,sy=(sprite?.y??v)+point.dy
                strike(hit.type,variant,pose,sx,sy,tx,ty+(rock?13:style==='frost'?-10:0),
                    actor.display/actor.size,left,(a,b,c,r,opacity)=>this.px(a,b,c,r,opacity*alpha))
            }
        }
    }
    private px(x:number,y:number,c:number,r=2,a=1){
        this.g.fillStyle(c,a).fillRect(round(x-r*.5),round(y-r*.5),r,r)
    }
    private line(x:number,y:number,u:number,v:number,c:number,r:number,a:number){
        const n=Math.max(1,Math.ceil(Math.max(Math.abs(x-u),Math.abs(y-v))/Math.min(r,2)))
        this.g.fillStyle(c,a)
        for(let i=0;i<n;i++)this.g.fillRect(round(x+(u-x)*i/n-r*.5),round(y+(v-y)*i/n-r*.5),r,r)
    }
    private gleam(x:number,y:number,c:number,n:number,a:number){
        this.line(x-n,y,x+n,y,c,2,a)
        this.line(x,y-n*1.5,x,y+n*1.5,c,2,a)
        this.px(x,y,light,3,a)
    }
    private knightHit(weapon:number,x:number,y:number,tx:number,ty:number,t:number,a:number){
        const violet=0xdc93ff, ice=0x9feaff
        if(weapon===3){
            // Estoc : un trait effilé et une étoile au point de contact.
            const dx=tx-x,dy=ty-y,k=1.5/Math.max(1,Math.hypot(dx,dy))
            this.line(x,y,tx,ty,violet,4,a*(1-t))
            this.line(x+dy*k,y-dx*k,tx,ty,light,2,a*(1-t))
            this.gleam(tx,ty,ice,9*(1-t),a)
        }else if(weapon===2){
            // Masse : onde brisée en éclats d'améthyste.
            this.line(x,y,tx,ty,violet,3,a*(1-t))
            for(let i=0;i<14;i++){
                const angle=tau*i/14,r=(4+17*t)*(i%2?.8:1)
                this.px(tx+cos(angle)*r,ty+sin(angle)*r*.72,i%2?violet:light,3,a*(1-t))
            }
            this.gleam(tx,ty,light,7*(1-t),a)
        }else{
            this.cut(x,y,tx,ty,t,a,weapon===1?ice:violet,weapon===1)
        }
    }
    private cut(x:number,y:number,tx:number,ty:number,t:number,a:number,c:number,heavy:boolean){
        const ang=Math.atan2(ty-y,tx-x)
        this.line(x,y,tx,ty,c,2,a*(1-t))
        for(let j=0;j<20;j++){
            const theta=ang+2.7+t*2.7-j*.1
            const r=(heavy?19:14)-6*t
            const u=tx+cos(theta)*r,v=ty+sin(theta)*r
            this.px(u,v,0x752734,5,a*(1-j/20)*.65)
            this.px(u,v,c,j<10?3:2,a*(1-t*t))
            if(j<5)this.px(u,v,light,2,a)
        }
        for(let i=-2;i<=2;i++){
            const theta=ang+i*.6
            this.px(tx+cos(theta)*17*t,ty+sin(theta)*17*t+8*t*t,gold,2,a*(1-t))
        }
    }
    private burst(x:number,y:number,t:number,a:number){
        for(let i=0;i<8;i++){
            const b=i*tau/8, r=6+14*t, h=(8+i%3*6)*sin(t*Math.PI)
            const u=x+r*cos(b),v=y+r*.55*sin(b)
            this.line(u,v,u+cos(b)*4,v-h,0xc3362e,4,a*(1-t))
            this.line(u,v,u+cos(b)*4,v-h*.8,gold,2,a*(1-t))
            this.px(u,v-h-2,light,2,a*(1-t))
        }
    }
    private stream(x:number,y:number,tx:number,ty:number,t:number,a:number){
        const d=Math.hypot(tx-x,ty-y)||1, dx=(tx-x)/d,dy=(ty-y)/d
        const outer=0x5b167d, c=0xff66bf
        this.line(x,y,tx,ty,outer,7,.38*a)
        this.line(x,y,tx,ty,c,3,.8*a)
        this.line(x,y,tx,ty,0xfeffff,1,a)
        // Le courant tourne autour du trait central. Les cristaux sont orientés
        // suivant la trajectoire, les étincelles du seigneur se ramifient.
        const n=Math.max(6,Math.ceil(d/4))
        for(const side of [-1,1]){
            let u=x,v=y
            for(let i=1;i<=n;i++){
                const k=i/n, f=sin(k*Math.PI)
                const twist=side*f*(sin(i*27.3+Math.floor(t*2))*7)
                const X=x+k*(tx-x)+dy*twist,Y=y+k*(ty-y)-dx*twist
                this.line(u,v,X,Y,c,2,a*.8)
                if(i%5===1)this.px(X,Y,0xffffff,2,a)
                u=X;v=Y
            }
        }
        for(let i=0;i<3;i++){
            const k=(i/3+t*.25)%1
            const X=x+k*(tx-x),Y=y+k*(ty-y)
            for(let j=-5;j<=5;j++){
                const r=round((5-Math.abs(j))*.67)
                this.px(X+dx*j,Y+dy*j,outer,2*r+1,a)
                this.px(X+dx*j-dy,Y+dy*j+dx,j>0?light:c,Math.max(1,r+1),a)
            }
        }
        this.gleam(x,y,c,5+sin(t)*2,a)
        for(let i=0;i<7;i++){
            const k=(i*.39+t*.19)%1,b=i*2.4,r=7+k*13
            const X=tx+r*cos(b),Y=ty+r*sin(b)-sin(k*Math.PI)*7
            this.line(X,Y,X-cos(b)*7,Y-sin(b)*7,c,3,a*(1-k))
            this.px(X,Y,light,2,a*(1-k))
        }
        this.gleam(tx,ty,c,7,a)
    }
    private ring(x:number,y:number,r:number,heal:boolean,t:number,alpha:number){
        const c=heal?0x58ffbc:0xff763e, tone=heal?0x097780:0xad2342
        const a=alpha*Math.min(1,3*(1-t)), k=1-(1-Math.min(1,t*1.75))**3
        const radius=r*k
        for(let i=0;i<144;i++){
            const theta=i*tau/144, dx=cos(theta),dy=sin(theta)
            const u=x+dx*radius,v=y+dy*radius
            if(i%3)this.px(x+dx*r,y+dy*r,c,2,a*.75)
            if(heal){
                const h=18*t*(1+sin(theta*6+t*9))
                this.px(u,v-h,c,3,a*.75)
                if(i%9===0)this.gleam(u,v-h,c,4,a)
            }else{
                const b=theta+tau/144
                this.line(u,v,x+radius*cos(b),y+radius*sin(b),tone,5,a*.68)
                this.line(u,v,x+radius*cos(b),y+radius*sin(b),i%4?c:light,2,a)
                if(i%12===0){
                    const h=sin(t*Math.PI)*(15+8*cos(theta*3))
                    this.line(u,v,u-dy*7,v-h,tone,6,a)
                    this.line(u,v,u-dy*7,v-h,c,3,a)
                    this.px(u-dy*7,v-h,light,3,a)
                }
            }
        }
    }
}
