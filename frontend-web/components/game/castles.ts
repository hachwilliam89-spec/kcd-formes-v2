/** Pixel-art natif : brèches corrompues propres aux biomes. */
export const FORT_WIDTH = 144
export const FORT_HEIGHT = 176
export const PORTAL_FRAMES = 32
export function paintPortal(ctx: CanvasRenderingContext2D, mapId: string, phase = 0) {
    const ice = mapId === 'fourche', forest = mapId === 'spring', autumn = mapId === 'autumn'
    const shade = ice ? '#496b93' : forest ? '#526e64' : autumn ? '#454256' : '#89604c'
    const magic = ice ? '#ba88ff' : forest ? '#c3ea66' : autumn ? '#df81f7' : '#ff785c'
    const r = (c: string, x: number, y: number, w: number, h: number) => {
        ctx.fillStyle = c; ctx.fillRect(Math.round(x), Math.round(y), Math.round(w), Math.round(h))
    }
    const poly = (c: string, pts: number[][]) => {
        ctx.fillStyle = c; ctx.beginPath(); pts.forEach(([x,y], i) => i ? ctx.lineTo(x,y) : ctx.moveTo(x,y)); ctx.closePath(); ctx.fill()
    }
    const gem = (x: number, y: number, size: number) => {
        poly(shade, [[x,y-size-2],[x+size+2,y],[x,y+size+2],[x-size-2,y]])
        poly(magic, [[x,y-size],[x+size,y],[x,y+size],[x-size,y]])
        poly('#f1ffff', [[x,y-size],[x,y+2],[x-size,y]])
    }
    ctx.imageSmoothingEnabled = false
    r('#16243133',10,157,124,10); r('#16243155',20,158,104,6)
    const dark = ice ? '#343751' : forest ? '#354437' : autumn ? '#373044' : '#513a39'
    poly('#201e30',[[26,154],[31,69],[48,39],[69,28],[95,43],[114,76],[119,154]])
    poly(magic+'55',[[39,150],[40,79],[51,53],[72,42],[93,57],[105,86],[105,151]])
    poly('#191b32',[[47,150],[46,87],[56,61],[73,52],[88,65],[98,92],[98,150]])
    // Vortex elliptique : spirales effilées et poussières aspirées. La phase
    // boucle sur 2π ; chaque image est précalculée, aucun dessin par tick.
    const turn = phase * Math.PI * 2
    ctx.save()
    ctx.beginPath(); ctx.ellipse(72, 105, 25, 43, 0, 0, Math.PI * 2); ctx.clip()
    for(let ring=12;ring>0;ring--) {
        ctx.fillStyle = ring % 2 ? '#26243f' : '#302b4b'
        ctx.beginPath(); ctx.ellipse(72,105,ring*2.1,ring*3.6,0,0,Math.PI*2);ctx.fill()
    }
    for(let arm=0;arm<3;arm++) {
        for(let step=0;step<76;step++) {
            const t=step/75, radius=3+22*t
            const angle=turn+arm*Math.PI*2/3+t*5.6
            const x=72+Math.cos(angle)*radius, y=105+Math.sin(angle)*radius*1.7
            const size=t>0.45 ? 3 : 2
            r(magic+'55',x-2,y-2,size+4,size+4)
            r(magic,x,y,size,size)
            if(step%4===0) r('#f2e5ff',x,y,1,2)
        }
    }
    for(let mote=0;mote<12;mote++) {
        const t=((mote/12-phase)%1+1)%1
        const angle=mote*2.4+turn+t*4
        r('#f6eaff',72+Math.cos(angle)*24*t,105+Math.sin(angle)*40*t,2,2)
    }
    const pulse=1+Math.sin(turn)*0.12
    ctx.fillStyle='#131424';ctx.beginPath();ctx.ellipse(72,105,4*pulse,7*pulse,0,0,Math.PI*2);ctx.fill()
    ctx.restore()
    for(const [x,y,h] of [[23,68,87],[102,78,77],[35,42,39],[91,48,42]]) {
        poly('#1e202b',[[x-3,y+h],[x,y],[x+11,y-15],[x+20,y+h]])
        poly(dark,[[x,y+h],[x+3,y],[x+10,y-10],[x+16,y+h]])
        r(shade,x+3,y+10,3,h-13)
        for(let yy=y+18;yy<y+h-6;yy+=18) {r(magic,x+7,yy,5,2);r(magic,x+9,yy-3,2,8)}
    }
    poly(dark,[[40,55],[49,27],[65,34],[72,15],[80,35],[96,29],[104,61],[83,48],[64,45]])
    // Voussoirs sombres, sceau suspendu et deux braseros de la brèche.
    for(let i=0;i<11;i++){
        const a=(i-5)*.212, x=72+Math.sin(a)*39, y=92-Math.cos(a)*51
        r('#19192c',x-4,y-6,9,13)
        r(dark,x-3,y-5,7,10)
        r(shade,x-3,y-5,2,8)
        r(magic,x-2,y+2,5,2)
        if(i%2===0)r('#fff0cc',x,y+1,2,2)
    }
    for(const x of [30,110]){
        for(const yy of [84,113,139]){
            r('#1a1729',x-8,yy,19,6);r('#82604b',x-7,yy+1,17,3);r('#edac65',x-7,yy+1,9,1)
        }
        for(let d=-4;d<=4;d++){
            const h=12+Math.round(Math.sin(turn*3+d*.8+x)*5)-Math.abs(d)
            r(magic,x+d,112-h,1,h)
            if(Math.abs(d)<3)r('#fff4cb',x+d,112-h*.6,1,Math.ceil(h*.6))
        }
    }
    const elevation=2*Math.sin(turn)
    gem(72,34+elevation,10)
    r('#fefce2',70,27+elevation,3,13)
    r('#fff4d3',66,32+elevation,12,2)
    if(forest) for(const x of [28,107]) {
        poly('#252f2b',[[x-10,159],[x+3,114],[x-5,84],[x+10,107],[x+7,147],[x+21,159]])
        r('#728149',x+4,119,3,19)
    }
    if(ice) for(const x of [18,115]) poly('#89a9c9',[[x,155],[x+3,113],[x+13,135],[x+10,156]])
    r(dark,23,154,98,7);r(shade,29,154,87,2)
    for(const [x,y] of [[51,26],[102,59],[33,103],[115,39],[82,13]]) r(magic,x,y,2,3)
}
