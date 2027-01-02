import { createAwakening } from './awakening'

// Coordonnées de l'illustration. Les marqueurs et les effets partagent ce repère.
export const IW = 1672
export const IH = 941
export const lands = [
    { id: 'spring', title: 'Valfleur, duché du Printemps béni', x: 323, base: 731, top: 580, width: 213, gate: [144, 568] },
    { id: 'desert', title: 'Solkar, duché de l’Été ardent', x: 728, base: 722, top: 612, width: 213, gate: [547, 578] },
    { id: 'autumn', title: 'Akagane, duché de l’Automne écarlate', x: 1183, base: 723, top: 608, width: 182, gate: [990, 579] },
    { id: 'fourche', title: 'Nordheim, duché de l’Hiver éternel', x: 1566, base: 698, top: 546, width: 179, gate: [1394, 570] },
]
const { sin, cos, round } = Math
const lanterns = [[544,303],[636,239],[1085,251],[1153,320],[572,376],[781,302],[910,341]]
const lights = [[807,329],[846,345],[881,362],[747,349],[952,352],[684,367],[870,232],[914,327],[815,282]]

export function createWarScene(ctx: CanvasRenderingContext2D, intro = false) {
    const opening = intro ? createAwakening(ctx,lands) : null
    // Halos précalculés, partagés entre les fenêtres, les lanternes et les torches.
    function halo(color: string) {
        const c = document.createElement('canvas')
        c.width = c.height = 96
        const g = c.getContext('2d')!
        const glow = g.createRadialGradient(48,48,0,48,48,48)
        glow.addColorStop(0, color)
        glow.addColorStop(.35, color+'77')
        glow.addColorStop(1, color+'00')
        g.fillStyle = glow
        g.fillRect(0,0,96,96)
        return c
    }
    const amber = halo('#ffb338'), pink = halo('#f15cff')
    function pixel(x:number,y:number,color:string,w=2,h=w) {
        ctx.fillStyle = color
        ctx.fillRect(round(x),round(y),w,h)
    }
    function star(x:number,y:number,size:number) {
        pixel(x-size,y,'#fff5b9',size*2+1,1)
        pixel(x,y-size-1,'#ffffff',1,size*2+3)
    }
    function invasion(t:number, i:number) {
        const { gate:[x,y], x:castle, base } = lands[i]
        const phase = t*2+i*4
        ctx.globalAlpha = .25+.16*sin(phase)
        ctx.drawImage(pink,x-53,y-65,106,130)
        for(let j=0;j<36;j++) {
            const a = j*2.4+t*(j%2 ? 1.7 : -1.1)
            const f = (j*.387+t*.52)%1
            ctx.globalAlpha = sin(f*Math.PI)
            pixel(x+(20+10*f)*cos(a),y+(32+14*f)*sin(a)-9*f,j%4 ? '#ff9cff':'#fffcff',j%3?2:3)
        }
        // Les éclaireurs suivent le défilé des troupes jusqu'au pied du château.
        for(let j=0;j<12;j++) {
            const f = (j/12+t*.063)%1
            const u = x+f*(castle-x-84)+sin(f*8)*4
            const v = y+36+f*(base-y-85)+sin(f*9)*3
            ctx.globalAlpha = Math.min(1,f*12,(1-f)*12)
            const step = sin(t*13+j*3)
            pixel(u-3,v-8,'#241831',6,7)
            pixel(u-2,v-11,'#211934',4,4)
            pixel(u-2,v-11,'#9b7896',3,1)
            pixel(u-2,v-1,'#211934',2,step>0?3:1)
            pixel(u+1,v-1,'#211934',2,step<0?3:1)
            if(j%3===0) {
                pixel(u+3,v-14,'#482337',1,10)
                ctx.drawImage(amber,u-6,v-25,20,20)
                pixel(u+2,v-16+step,'#ffb837',3,4)
                pixel(u+3,v-16,'#fffac7',1,3)
            }
        }
        ctx.globalAlpha = 1
    }
    function flock(t:number) {
        for(let j=0;j<6;j++) {
            const f = (t*.026+1-j*.009)%1
            const x = f*IW, y = 328-98*sin(f*Math.PI)+j%3*12+sin(t*.8+j)*6
            ctx.globalAlpha = Math.min(1, Math.max(0, Math.abs(x-831)-194)/50)
            const flap = sin(t*6-j*1.3)*(.36+.35*cos(t*1.4+j*.3))-.25
            for(let k=-6;k<=6;k++)pixel(x+k,y+Math.abs(k)*flap+k*k*.04,'#22203d',2,Math.abs(k)<3?3:2)
        }
    }
    return (t:number,dx:number,dy:number,cx:number,cy:number) => {
        ctx.clearRect(0,0,IW,IH)
        ctx.globalCompositeOperation = 'lighter'
        for(const [i,[u,v]] of lanterns.entries()){
            const x = u+(i>=5?dx:cx), y = v+(i>=5?dy:cy)
            const r = 30+9*sin(t*2+i)
            ctx.globalAlpha = .36+.13*cos(t*3+i)
            ctx.drawImage(amber,x-r,y-r,r*2,r*2)
            for(let j=0;j<4;j++) {
                const f=(t*.27+j*.27+i*.81)%1
                ctx.globalAlpha = .85*sin(f*Math.PI)
                pixel(x+6*sin(6*f+j),y+9+f*49,'#ffd56d',2,3)
            }
        }
        ctx.save()
        ctx.translate(dx,dy)
        lights.forEach(([x,y],i)=>{
            ctx.globalAlpha = .18+.16*sin(t*2+i*7)
            ctx.drawImage(amber,x-16,y-21,32,42)
        })
        for(const x of [723,947])for(let i=0;i<32;i++){
            const f=(i*.397+t*(.56+.09*(i%4)))%1
            ctx.globalAlpha = .36*(1-f)
            pixel(x+i%10-5+sin(i+f*7),389+f*143,'#a2e8ff',1+i%2,5+i%13)
        }
        ctx.restore()
        for(let i=0;i<22;i++){
            ctx.globalAlpha = .75*Math.max(0,sin(t*(.7+i%4*.19)+i*131))**6
            star(48+i*137%1570,46+i*31%94,1)
        }
        ctx.globalAlpha = 1
        ctx.globalCompositeOperation = 'source-over'
        lands.forEach((_,i)=>invasion(t,i))
        flock(t)
        for(let i=0;i<65;i++) {
            const f = (i*.233+t*.095)%1
            const zone = i%4
            const x = zone*418+39+(i*83%333)+sin(i+f*5)*22
            const y = 501+f*308+sin(t+i)*4
            ctx.globalAlpha = .9*sin(f*Math.PI)
            pixel(x,y,['#ffcbdf','#ffe88f','#f96e30','#ffffff'][zone],zone===3?3:4,2)
            if(zone%2===0)pixel(x+sin(i+t)*3,y+1,zone?'#ffbf43':'#f684ae',2,3)
        }
        ctx.globalAlpha = 1
        opening?.(t)
    }
}
