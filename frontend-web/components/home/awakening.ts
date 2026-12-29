import { createDragon } from './skyDragon'

const { sin, round } = Math

// Salves décalées depuis les colonnes d'assaut vers les remparts.
export function createAwakening(ctx:CanvasRenderingContext2D, lands:readonly {x:number;base:number;gate:number[]}[]) {
    const dragon = createDragon()
    function block(x:number,y:number,w:number,color:string) {
        ctx.fillStyle = color
        ctx.fillRect(round(x),round(y),w,w)
    }
    function volley(i:number,age:number) {
        const { gate:[gx,gy],x,base } = lands[i]
        const start = gx+24, end = x-40
        const rise = 62+i%3*13
        const ground = base-39
        const flight = 1.15
        for(let j=0;j<20;j++) {
            const f = (age-j*.021)/flight
            if(f<0 || f>1) continue
            const u = start+(end-start)*f
            const v = gy+37+(ground-gy-37)*f-4*rise*f*(1-f)
            ctx.globalAlpha = 1-j/20
            if(j>6) block(u,v+sin(j*3)*3,5,'#402332')
            else {
                block(u-3,v-3,7,'#c73b19')
                block(u-2,v-2,4,j<2?'#fffbd3':'#ffaf26')
            }
        }
        const t = age-flight
        if(t<0) return
        // Éclats balistiques, puis fumée emportée vers la droite.
        for(let j=0;j<26;j++) {
            const f = t/(1.6+j%7*.32)
            if(f>=1) continue
            const w = round(5+f*15)
            ctx.globalAlpha = .68*(1-f)
            block(end+sin(j*7)*12+f*f*51-w/2, ground-f*90-j%5*3,w,
                j%3?'#261d30':'#503a41')
        }
        if(t>.75) return
        ctx.globalAlpha = 1-t/.75
        for(let j=0;j<32;j++) {
            const y = ground-t*(60+j%9*17)+240*t*t
            if(y<ground) block(end+sin(j*13)*t*68,y,2+j%4,j%3?'#ff7020':'#ffdb76')
        }
        ctx.globalAlpha = Math.exp(-t*10)
        const r = 28+42*t
        ctx.drawImage(fire,end-r,ground-r,r*2,r*2)
    }
    const fire = document.createElement('canvas')
    fire.width = fire.height = 96
    const g = fire.getContext('2d')!
    const glow = g.createRadialGradient(48,48,0,48,48,48)
    glow.addColorStop(0,'#ffffcd')
    glow.addColorStop(.4,'#ff912a')
    glow.addColorStop(1,'#ff320000')
    g.fillStyle = glow
    g.fillRect(0,0,96,96)
    return (t:number)=>{
        ctx.save()
        lands.forEach((_,i)=>{
            const age = (t-[1.4,3.8,.65,2.1][i])%13
            if(age>=0 && age<5) volley(i,age)
        })
        ctx.restore()
        dragon(ctx,t)
    }
}
