// Planche originale War Seasons. Regénérer avec node scripts/fortifications.mjs.
// 1 pixel logique = 1 pixel Phaser. Douze phases par cycle, rangées 0–11 pour
// les bâtiments, 12–23 pour les armes pivotantes ou le mage en canalisation.
import { deflateSync, crc32 } from 'node:zlib'
import { writeFileSync, mkdirSync } from 'node:fs'

const output = new URL('../frontend-web/public/fortifications/', import.meta.url)
mkdirSync(output, { recursive: true })
const frames = 12, width = 40, height = 64
const mounts = { ARCHER: [29, 24, 21], MAGE: [22, 18, 15], CATAPULT: [35, 32, 29], BALLISTA: [30, 26, 22] }
const seasons = ['desert', 'spring', 'autumn', 'snow']
const types = Object.keys(mounts)
writeFileSync(new URL('../../components/game/fortifications.json',output),
    JSON.stringify({ width, height, frames, mounts, types, seasons }, null, 2) + '\n')

// PNG RGBA sans dépendance de dessin et sans lissage des diagonales.
function u32(n) {
    const b = Buffer.alloc(4)
    b.writeUInt32BE(n)
    return b
}
function chunk(type, data) {
    const b = Buffer.concat([Buffer.from(type), data])
    return Buffer.concat([u32(data.length), b, u32(crc32(b))])
}
function sheet(w, h) {
    const stride = 4*w + 1
    const pixels = Buffer.alloc(stride*h)
    return {
        pixels, stride,
        save(file) {
            const header = Buffer.concat([u32(w),u32(h),Buffer.from([8,6,0,0,0])])
            writeFileSync(file, Buffer.concat([
                Buffer.from([137,80,78,71,13,10,26,10]), chunk('IHDR', header),
                chunk('IDAT', deflateSync(pixels,{level:9})), chunk('IEND',Buffer.alloc(0)),
            ]))
        },
    }
}
// Palette commune aux portraits et aux sprites sur le plateau.
const ink = '211b2c', shadow = '0b0c21bc'
const stone = ['30283a','504559','74697a','a19a98','c8c0ab','f5dfb5']
const wood = ['372133','623336','8d4932','b86b39','dc9351','ffd389']
const gold = ['522934','91512c','c27c32','eea93c','ffdb73','fff2bc']
const steel = ['242133','333047','526180','84949e','c5cdc2','fff0cf']
const azure = ['151c37','233258','344d83','477e9e','8bced8','e9f4dc']
const red = ['42182a','842631','bc3231','e74e31','ff9252','fff0b7']
const jade = ['142537','18424a','176266','308f81','65d1a2','b9ffe2']
const blue = ['1e1a3e','3a2964','564597','6b79c9','8ac4fa','e9ffff']
const ice = ['203260','236389','11aabe','3fe8ed','b6fffa','ffffff']
const fire = ['6a1a2f','b42632','fb5120','ff9220','ffdc42','fffccc']
const snow = ['425179','839cc4','bfdbea','f5fffa']
const rose = ['913356','d55c79','ff9d9e','ffe0ce']
let atlas, offset, frame, phase, season, tier, mount
const cache = new Map()
function px(x,y,c) {
    x=Math.round(x); y=Math.round(y)
    if (x<0 || x>=width || y<0 || y>=height) return
    if (!cache.has(c)) cache.set(c, parseInt(c.length===6 ? c+'ff' : c,16))
    atlas.pixels.writeUInt32BE(cache.get(c), offset+y*atlas.stride+4*x)
}
function box(x,y,w,h,c) {
    for(let j=0;j<h;j++) for(let i=0;i<w;i++) px(x+i,y+j,c)
}
function line(x,y,a,b,c) {
    const n=Math.max(Math.abs(x-a),Math.abs(y-b),1)
    for(let i=0;i<=n;i++) px(x+(a-x)*i/n,y+(b-y)*i/n,c)
}
function oval(x,y,w,h,c) {
    for(let j=-h;j<=h;j++) {
        const d=Math.round(w*Math.sqrt(1-(j/(h+.35))**2))
        box(x-d,y+j,2*d+1,1,c)
    }
}
function diamond(x,y,w,h,p) {
    for(let j=-h;j<=h;j++){
        const d=Math.round(w*(1-Math.abs(j)/(h+.2)))
        line(x-d,y+j,x+d,y+j,ink)
        if(d>0){
            line(x-d+1,y+j,x,y+j,p[j<0?4:2])
            line(x,y+j,x+d-1,y+j,p[j<0?3:1])
            px(x,y+j,p[j<0?5:3])
        }
    }
}
function twinkle(x,y,n,p) {
    const v=(frame+n)%12
    if(v>6)return
    if(v>=2&&v<=4){
        line(x-1,y,x+1,y,p[3])
        const r=v===3?2:1
        line(x,y-r,x,y+r,p[4])
    }
    px(x,y,p[5])
}
function trim(x,y,w,p=gold) {
    box(x,y,w,4,ink)
    box(x+1,y+1,w-2,2,p[2])
    box(x+1,y+1,w-3,1,p[4])
    box(x+2,y+1,Math.floor(w/4),1,p[5])
    box(x+w-4,y+1,3,2,p[1])
    for(let i=x+3;i<x+w-3;i+=6)px(i,y+2,p[0])
}
function column(x,y,w,h,p) {
    box(x,y,w,h,ink)
    box(x+1,y+1,w-2,h-2,p[1])
    box(x+1,y+1,w-3,h-2,p[3])
    line(x+1,y+1,x+1,y+h-3,p[4])
    for(let i=3;i<h-2;i+=6)px(x+2,y+i,p[2])
    for(const dy of [1,h-4]) {
        box(x,y+dy,w,3,ink)
        box(x+1,y+dy,w-2,2,steel[2])
        px(x+1,y+dy,steel[5])
    }
}
function masonry(x,y,w,h,p) {
    box(x,y,w,h,ink)
    for(let j=1;j<h-1;j++){
        for(let i=1;i<w-1;i++){
            const joint=(i+3*Math.floor(j/4))%7
            let tone=i<w*.2?4:i<w*.65?3:i<w*.82?2:1
            if(j%4===0)tone-=2
            else if(joint===0)tone--
            else if(j%4===1)tone++
            if((x+i*13+j*23)%37===1)tone--
            px(x+i,y+j,p[Math.max(0,Math.min(5,tone))])
        }
    }
    box(x+1,y+1,w-2,2,p[1])
}
function lantern(x,y,p) {
    box(x-2,y-2,5,7,ink)
    box(x-1,y-3,3,9,ink)
    box(x-1,y-1,3,5,p[1])
    box(x-1,y-1,2,4,p[3])
    box(x,y-1,1,3,p[(frame+x)%6<2?4:5])
    line(x-2,y+4,x+2,y+4,gold[2])
}
function flag(x,y,s,p,long) {
    box(x-1,y,3,17,ink)
    line(x,y,x,y+14,gold[2])
    diamond(x,y,1,2,gold)
    const w=long?11:8
    for(let i=1;i<=w;i++) {
        const top=y+2+Math.round(Math.sin(phase-i*.62)*i/7)
        const h=long?7:5
        const tip=i>w-3?i-(w-3):0
        box(x+s*i,top,1,h+1,ink)
        box(x+s*i,top+1,1,h-1-tip,p[2+Math.round(Math.sin(phase-i*.64))])
        px(x+s*i,top+1,p[4])
        if(long&&i<6)px(x+s*i,top+h-1,gold[4])
        if(long&&(i===3||i===4))px(x+s*i,top+3,gold[5])
    }
}
function banner(x,y,h,p) {
    for(let i=-3;i<=3;i++) {
        const n=h-Math.abs(i)
        box(x+i,y,1,n,ink)
        if(Math.abs(i)<3)box(x+i,y+1,1,n-2,p[i<0?3:2])
        px(x+i,y+n-2,gold[3])
    }
    diamond(x,y+4,2,3,gold)
}
function weather(x,y,w) {
    if(season==='snow') {
        for(let i=0;i<w;i++){
            const h=1+Number(i%9<5)+Number(i%13===2)
            box(x+i,y-h,1,h,snow[2])
            px(x+i,y-h,snow[3])
            if(i%11===2)box(x+i,y,1,2,snow[2])
        }
    } else {
        const p=season==='spring'?rose:season==='autumn'?red:wood
        for(let i=0;i<w;i++)if((i*7+y)%11<3){
            px(x+i,y-1,p[2]);px(x+i+1,y-2,season==='autumn'?gold[3]:p[3])
        }
    }
}
function arch(x,y,h,p) {
    box(x-4,y+2,9,h-2,ink)
    box(x-3,y+1,7,h-1,ink)
    box(x-2,y,5,h,ink)
    for(let i=-3;i<=3;i++) {
        const dy=Math.abs(i)<2?1:Math.abs(i)
        box(x+i,y+dy,1,h-dy-1,p[i%2===0?1:2])
    }
    box(x,y+2,1,h-2,ink)
    box(x-3,y+4,7,1,ink)
    px(x-1,y+6,gold[4]);px(x+1,y+6,gold[3])
}
function turret(x,y,h,p) {
    masonry(x-4,y,9,h,stone)
    box(x-1,y+2,3,6,ink)
    box(x,y+3,1,3,fire[4])
    for(let j=0;j<9;j++){
        const d=Math.floor(j*.65)
        line(x-d,y-9+j,x+d,y-9+j,ink)
        if(d>0)line(x-d+1,y-9+j,x+d-1,y-9+j,p[j%3===0?1:2])
        if(d>1)px(x-d+1,y-9+j,p[4])
    }
    trim(x-5,y-2,11,gold)
    weather(x-4,y-2,9)
    px(x,y-9,gold[5])
}
function wheel(x,y,r){
    oval(x,y,r+1,r+1,ink)
    oval(x,y,r,r,wood[3])
    oval(x,y,r-1,r-1,wood[0])
    for(const s of [-1,1])line(x-3,y+s*3,x+3,y-s*3,wood[3])
    line(x,y-r,x,y+r,wood[4])
    line(x-r,y,x+r,y,wood[2])
    oval(x,y,2,2,ink);oval(x,y,1,1,tier===1?steel[4]:gold[3])
    px(x-1,y-1,gold[5])
}
function brazier(x,y){
    for(let i=0;i<5;i++){
        const h=4+(i*5+frame*7)%4
        box(x+i-2,y-h,1,h,fire[2])
        box(x+i-2,y-3,1,3,fire[4])
    }
    box(x-1,y-4,2,4,fire[5])
    px(x+(frame%3)-1,y-8-frame%4,fire[3])
    trim(x-3,y,7,steel)
}
function dragon(x,y,s){
    for(let i=0;i<10;i++){
        const dx=x+s*Math.round(3*Math.sin(i*.4))
        box(dx-3,y+10-i,7,3,ink)
        box(dx-2,y+10-i,5,1,jade[2])
        px(dx-s*2,y+10-i,gold[3])
        if(i%3===0)box(dx+s*3-1,y+8-i,3,2,gold[3])
    }
    for(let i=0;i<8;i++){
        line(x,y-i,x+s*(6-i),y-i-3,ink)
        if(i<6)line(x,y-i,x+s*(5-i),y-i-2,gold[3])
    }
    box(x-4,y-3,9,7,ink);box(x-3,y-2,7,5,jade[2])
    box(x-s*3-2,y,5,4,ink);box(x-s*3-1,y,3,2,jade[4])
    line(x+s*2,y-2,x-s*2,y,gold[4]);px(x,y,fire[2])
    px(x-s*3,y+3,gold[5])
}
const ash=['252132','423547','675566','938381','c2afa0','ffe5ae']
const slate=['201f32','32334b','465175','607e9a','9ac5ce','ffe7bc']
const oak=['291e2a','543039','854536','b86b43','e5995a','ffe6a3']
// Projection commune. Le côté droit recule vers le haut, le point de
// fixation des armes reste à l’aplomb du centre de la case.
function face(pts,c) {
    const ys=pts.map(p=>p[1])
    for(let y=Math.min(...ys);y<=Math.max(...ys);y++){
        const xs=[]
        for(let i=0;i<pts.length;i++){
            const [a,b]=pts[i],[x,z]=pts[(i+1)%pts.length]
            if(y>=Math.min(b,z)&&y<=Math.max(b,z)){
                if(b===z)xs.push(a,x)
                else xs.push(a+(x-a)*(y-b)/(z-b))
            }
        }
        const x=Math.round(Math.min(...xs)),x1=Math.round(Math.max(...xs))
        box(x,y,x1-x+1,1,c)
    }
}
function girder(x,y,a,b,w,p,lit=1){
    const shift=Math.abs(b-y)>Math.abs(a-x)
    for(let i=-1;i<=w;i++){
        const c=i===-1||i===w?ink:i===0?p[lit+3]:i===w-1?p[lit]:p[lit+2]
        line(x+(shift?i:0),y+(shift?0:i),a+(shift?i:0),b+(shift?0:i),c)
    }
}
function block(x,y,w,d,h,p,step=0){
    // Façade tournée vers la gauche, retour à droite en demi-teinte.
    const u=x+w,r=Math.round(w*.19),s=Math.round(d*.55)
    for(let i=0;i<=w+d;i++){
        const front=i<w
        const base=front ? y+Math.round(i*r/w) : y+r-Math.round((i-w)*s/d)
        for(let j=0;j<=h;j++){
            let c=front?p[3]:p[1]
            if(step){
                const row=Math.floor((j-1)/step)
                const joint=(i+4*(row%2))%7
                const k=front?3:1
                c=j%step===0||joint===0?p[k-1] : p[k]
                if(j%step===step-1&&joint>0&&joint<5)c=p[k+1]
                if(joint===1&&(row%3)===0)c=p[k+1]
            }
            if(j===0||i===w+d||i===0)c=ink
            if(j===h-1&&front)c=p[4]
            if(i===w-1&&j>0)c=p[4]
            if(i===w&&j>0)c=p[0]
            px(x+i,base-j,c)
        }
    }
    const a=y-h
    face([[x,a],[x+d,a-s],[u+d,a+r-s],[u,a+r]],ink)
    face([[x+2,a],[x+d,a-s+1],[u+d-2,a+r-s],[u,a+r-1]],p[3])
    line(x+1,a,u-1,a+r,p[5])
    line(u,a+r-1,u+d-1,a+r-s,p[2])
    line(x+1,a-1,x+d,a-s,p[4])
}
function plinth() {
    oval(21,57,18,5,'180e2169')
    oval(20,57,16,4,'120f23bd')
    block(4,58,21,10,4,ash,3)
    for(const [x,y] of [[5,59],[29,60],[31,58],[11,61]]){
        box(x,y,3,1,oak[1]);px(x+1,y-1,oak[4])
    }
}
function castellation(x,y,p){
    block(x,y,4,3,4,p)
    if(season==='snow')line(x,y-4,x+4,y-3,snow[3])
}
function archer(){
    const m=mount,t=tier,p=t===1?oak:ash
    plinth()
    if(t===1){
        // Poteaux, contrefiches et échelle dans la pénombre.
        face([[9,35],[33,31],[33,54],[24,58],[9,55]],ink)
        face([[10,37],[22,40],[22,57],[10,54]],oak[1])
        face([[23,38],[31,34],[31,52],[23,57]],'342336')
        girder(23,39,32,51,2,oak,0)
        girder(24,56,31,37,2,oak,0)
        for(let i=0;i<5;i++)line(12,43+3*i,19,44+3*i,oak[3])
        girder(12,42,12,56,1,ash,0)
        girder(19,43,19,58,1,ash,0)
        for(const [x,y] of [[30,54],[8,56],[22,59]]) {
            girder(x,35,x,y,3,oak,x===30?0:1)
            for(const h of [y-4,38]){
                box(x-1,h,5,3,ink)
                box(x,h,3,2,slate[2]);px(x,h,slate[5])
            }
        }
        girder(7,38,12,44,2,oak)
        girder(21,44,25,39,2,oak)
    }else{
        block(8,55,16,9,57-m-6,ash,4)
        block(7,56,17,10,3,slate)
        arch(15,44,13,oak)
        for (const [x,y] of [[8,54],[21,56],[30,52]]) {
            girder(x,m+9,x,y,3,x===30?slate:ash,x===30?0:1)
            box(x,y-1,3,2,slate[2])
        }
        for(const y of [37,45]){box(26,y,3,6,ink);box(27,y+2,1,3,fire[3])}
        lantern(10,41,fire)
        if(t===3) {
            turret(31,35,18,slate)
            turret(6,38,17,slate)
            banner(31,39,12,red)
        }
    }
    // Plancher et bandeau, larges pans visibles autour du pivot.
    block(4,m+8,21,11,4,t===1?oak:slate)
    block(3,m+5,22,12,3,p)
    for(let i=0;i<5;i++)line(6+2*i,m+1-i,24+2*i,m+5-i,p[2])
    if(t===1) {
        for(const [x,y] of [[5,m+3],[23,m+6],[34,m+1]])castellation(x-1,y,oak)
        girder(5,m,23,m+4,2,slate)
        girder(26,m+3,35,m-2,2,slate,0)
    }else{
        for(let i=0;i<4;i++)castellation(3+6*i,m+3+i,p)
        for(let i=0;i<2;i++)castellation(26+i*5,m+4-i*3,slate)
        if(t===3)line(3,m+6,25,m+10,gold[4])
    }
    // Fanion d'arrière-plan, écu décentré, lumière de la guérite.
    const mast=11
    line(mast,m-15,mast,m-2,ink)
    flag(mast,m-17,1,red,true)
    if(t===3)flag(31,m-13,-1,red,false)
    banner(16,m+7,11,azure)
    if(t===1){
        box(14,m+9,4,6,azure[3])
        line(14,m+9,14,m+14,azure[4])
        diamond(16,m+11,1,2,gold)
        line(5,m,11,m+1,slate[4])
        line(18,m+3,23,m+4,slate[4])
        box(8,47,1,4,oak[5])
    }
    if(t===1)lantern(27,39,fire)
    oval(20,m,6,3,ink);oval(20,m-1,4,2,slate[3])
}
function mage(active) {
    const m=mount,h=m+12
    plinth()
    block(8,55,17,8,55-h,slate,4)
    block(6,56,19,10,4,slate)
    for(const [x,y] of [[8,54],[22,56],[30,52]]){
        girder(x,h,x,y,3,slate,x===30?0:1)
        box(x,y-2,3,2,gold[3]);px(x,y-2,steel[4])
    }
    arch(16,44,12,blue)
    line(16,46,16,54,ice[3])
    for(const x of [26,29]){
        box(x,39-(x-26),2,8,ink)
        box(x,40-(x-26),1,5,ice[3])
    }
    block(5,h+4,20,11,4,slate)
    block(4,h+1,21,11,2,gold)
    oval(20,h-3,11,3,slate[0]);oval(20,h-4,8,2,blue[2]);oval(20,h-4,6,1,ice[3])
    for(const s of [-1,1]){
        const x=20+s*12,y=h-2-s*2
        girder(x-1,y-6,x-1,y,3,slate)
        diamond(x,y-8,2,4, tier===1?gold:ice)
    }
    if(season==='snow')line(6,h-1,14,h+1,snow[3])
    diamond(16,h+5,4,5,gold)
    diamond(16,h+5,2,3,ice)
    const y=m-2+Math.round(Math.sin(phase)*(active?2:1))
    const r=4+tier
    oval(20,y,r+5,r+5,'78bfff18')
    oval(20,y,r+3,r+3,'64e6ff41')
    oval(20,y,r+1,r+1,'63cbf880')
    if(tier===3){
        for(let i=0;i<64;i++){const t=i*Math.PI/32;px(20+14*Math.cos(t),y+9*Math.sin(t)-3*Math.cos(t),gold[4])}
    }
    diamond(20,y,r,r+3,active?ice:blue)
    line(20,y-r,17,y,ice[4]);line(21,y+4,24,y,ice[2])
    if(tier>1)for(const x of [9,31])diamond(x,y,2,4,ice)
    if(tier===3)banner(8,h+9,13,blue)
    for(let i=0;i<3;i++){
        const a=phase+i*2*Math.PI/3
        if(Math.sin(a)>0||Math.abs(Math.cos(a))>.6)diamond(20+(r+6)*Math.cos(a),y+4*Math.sin(a)-3*Math.cos(a),1,2,ice)
    }
    if(active)diamond(20,y,3,5,ice)
    twinkle(15,y-4,2,ice)
}
// Les roues proches sont plus grandes, la jante est vue de biais.
function siegeWheel(x,y,r) {
    const p=tier===1?oak:tier===2?steel:gold
    const w=r-2
    oval(x+2,y,w+1,r+1,ink)
    oval(x+2,y,w,r,p[1])
    oval(x,y,w+1,r+1,ink)
    oval(x,y,w,r,p[3])
    oval(x,y,w-1,r-1,oak[0])
    line(x,y-r+1,x,y+r-1,p[3])
    for(const s of [-1,1])line(x-w+1,y-2*s,x+w-1,y+2*s,oak[3])
    diamond(x,y,2,3,tier===3?fire:steel)
    line(x-1,y-r,x+1,y-r,p[5])
}
function catapult(){
    const m=mount, p=tier===1?oak:slate
    oval(21,57,18,5,shadow)
    siegeWheel(30,49,6)
    if(tier===3)flag(11,10,-1,red,false)
    // Châssis à traverses et treuil sous le bras de lancement.
    block(4,54,22,10,7,p,4)
    block(5,48,20,10,3,oak)
    girder(23,48,31,40,2,p,0)
    girder(6,47,12,m-5,3,p)
    girder(24,49,12,m-5,3,p,0)
    girder(32,45,28,m-7,3,p,0)
    girder(23,48,28,m-7,3,p)
    for(const x of [7,10,13,16,19,22]){
        line(x,48,x,51,oak[1])
        px(x,49,oak[4])
    }
    girder(6,53,24,56,2,tier===3?gold:steel)
    siegeWheel(7,53,6)
    siegeWheel(25,55,7)
    if(tier===1)lantern(16,53,fire)
    else {
        diamond(16,53,5,7,tier===2?steel:gold)
        diamond(16,53,3,4,fire)
        twinkle(15,51,4,fire)
        girder(32,m+4,32,43,3,slate)
        brazier(33,m+5)
        if(tier===3){
            girder(4,m+4,4,45,3,slate)
            brazier(5,m+5)
            banner(30,40,12,red)
        }
    }
    // Cordages obliques, axe en bronze et engrenages décalés.
    for(const [x,y,a,b] of [[11,m-6,5,45],[29,m-9,35,43]]){
        line(x,y,a,b,ink)
        line(x+1,y,a+1,b,gold[3])
    }
    girder(10,m+1,29,m-3,4,tier===3?gold:steel)
    wheel(11,m+3,4)
    wheel(29,m-1,4)
    if(season==='snow')line(11,m,27,m-4,snow[3])
}
function ballista(){
    const m=mount, p=tier===1?oak:tier===2?slate:jade
    const trimColor=tier===3?gold:steel
    plinth()
    block(7,55,18,8,50-m,p,tier===1?0:4)
    block(6,56,19,9,4,trimColor)
    // Embrasures à l'ombre et contreforts du bastion.
    for(const y of [41,47]){
        face([[26,y],[31,y-3],[31,y],[26,y+3]],ink)
        line(27,y+2,30,y,p[3])
    }
    for(const [x,y] of [[8,54],[22,56],[31,51]]){
        girder(x,m+7,x,y,3,p,x===31?0:1)
        for(const v of [m+10,y-4]){
            box(x,v,3,3,ink)
            box(x,v,3,2,trimColor[2])
            px(x,v,trimColor[5])
        }
    }
    for(let i=0;i<3;i++)girder(12,43+4*i,20,45+4*i,2,p)
    block(4,m+10,21,11,5,p)
    block(3,m+6,22,11,3,trimColor)
    oval(20,m+1,10,4,ink)
    oval(20,m,8,3,p[2])
    if(tier===3){
        banner(16,38,17,jade)
        for(const [x,y,s] of [[7,39,-1],[32,35,1]]){
            dragon(x,y,s)
            twinkle(x,y,x%8,fire)
        }
    }else{
        diamond(16,m+10,4,6,tier===2?gold:steel)
        if(tier===2)banner(16,42,14,azure)
        for(const [x,y] of [[6,m+5],[33,m+2]]){
            girder(x-1,y-7,x-1,y,3,slate)
            diamond(x,y-8,2,5,tier===2?gold:steel)
            twinkle(x,y-8,x%9,steel)
        }
    }
    if(season==='snow')line(5,m+4,24,m+7,snow[3])
}
// Armement. La pointe regarde vers le nord, le pivot est au pixel (20, 32).
function bow(heavy){
    const kick=[0,3,5,3,1,0,0,0,0,0,0,0][frame]
    // Les branches fléchissent au recul pour rester dans le disque de rotation.
    const y=30+kick
    const span=(heavy?11:8)+tier*2-(heavy?Math.round(kick/2):0)
    const p=heavy?steel:wood
    const edge=tier===3?gold:steel
    const tail=y+(frame<4?3:8)
    for(const s of [-1,1]) {
        const a=20+span*s
        line(a,y+4,20,tail,ink)
        line(a,y+5,20,tail+1,stone[4])
        for(let i=0;i<=span;i++){
            const j=Math.round(5*(i/span)**2)
            const x=20+s*i
            box(x,y+j-2,1,heavy?6:5,ink)
            box(x,y+j-1,1,heavy?4:3,p[2])
            px(x,y+j-1,edge[4])
            if(heavy)px(x,y+j+1,p[3])
            if(tier>1&&i===span-3)box(x,y+j-1,1,3,gold[4])
        }
        if(heavy&&tier===3) {
            line(a,y+3,a-2*s,y-4,gold[2])
            line(a-s,y+3,a-3*s,y-4,gold[5])
        }
    }
    if(heavy)column(17,y-5,7,18,steel)
    if(frame===0||frame>5) {
        const top=y-(heavy?13:12)+(frame===6?4:0)
        box(19,top,3,tail-top+2,ink)
        line(20,top,20,tail,gold[4])
        diamond(20,top,heavy?3:2,4,tier===3?(heavy?jade:gold):steel)
        for(const s of [-1,1])line(20,tail-3,20+s*2,tail+1,heavy?jade[3]:red[3])
    }
    diamond(20,y+1,3,3,edge)
    if(heavy)px(20,y+1,jade[4])
    if(frame>0&&frame<4)twinkle(20,y-8,1,gold)
}
function sling(){
    const recoil=[0,6,10,12,10,7,3,1,0,0,0,0][frame]
    const y=(tier===3?22:20)+recoil
    const p=tier===1?wood:tier===2?steel:gold
    column(17,y,7,43-y,wood)
    box(15,39,11,7,ink);trim(15,40,11,p)
    diamond(20,33,5,4,p)
    oval(20,y,6,6,ink);oval(20,y,5,5,p[2])
    oval(20,y,4,4,wood[0])
    if(frame===0||frame>=7){
        oval(20,y,3,3,steel[2]);oval(19,y-1,2,1,steel[4])
        if(tier===3){
            for(let i=0;i<3;i++)line(18+i*2,y-1,17+i*2,y-6-(i+frame)%3,fire[2+i])
            diamond(20,y,3,4,fire)
        }
    }
}
function climate(){
    const summer=season==='desert'
    const p=summer?gold:season==='spring'?rose:season==='snow'?snow:red
    for(let i=0;i<3;i++){
        const t=(frame+i*4)%12
        if(t>=10)continue
        const x=5+i*15+Math.round(Math.sin(phase+i)*3)
        const y=summer?59-2*t-i*2:mount-10+3*t+i*3
        px(x,y,p[2]);px(x+1,y+(t%3===0?1:0),p[3])
        if(season==='autumn')px(x,y+1,gold[3])
    }
}
// Contrôle à la génération, sans coût dans Phaser. Même le coin le
// plus éloigné de chaque pixel opaque doit rester dans la largeur de la case.
function checkPivot(type) {
    for(let y=0;y<height;y++)for(let x=0;x<width;x++){
        if(!atlas.pixels[offset+y*atlas.stride+4*x+3])continue
        const dx=Math.abs(x+.5-width/2)+.5
        const dy=Math.abs(y+.5-height/2)+.5
        if(dx*dx+dy*dy>(width/2)**2)
            throw new Error(`${type} niveau ${tier}, image ${frame} : le pixel (${x}, ${y}) dépasse en rotation`)
    }
}

for(season of seasons) {
    atlas=sheet(width*frames,24*height)
    for(const [index,type] of types.entries())for(tier=1;tier<=3;tier++){
        mount=mounts[type][tier-1]
        for(frame=0;frame<frames;frame++){
            phase=frame*Math.PI/6
            const row=index*3+tier-1
            offset=1+row*height*atlas.stride+frame*width*4
            const base=active=>{
                if(type==='ARCHER')archer()
                if(type==='MAGE')mage(active)
                if(type==='CATAPULT')catapult()
                if(type==='BALLISTA')ballista()
                climate()
                if(tier===3)twinkle(10,38,4,gold)
            }
            base(false)
            offset+=12*height*atlas.stride
            if(type==='MAGE')base(true)
            else {
                if(type==='CATAPULT')sling()
                else bow(type==='BALLISTA')
                checkPivot(type)
            }
        }
    }
    atlas.save(new URL(season+'.png',output))
}

// Palissade de siège. Pointes vers le haut, tournée par la scène selon la voie.
atlas=sheet(width,width)
offset=1
oval(20,32,19,4,shadow)
for(let i=0;i<5;i++){
    const x=4+i*8, y=i%2?7:4
    column(x-3,y+6,7,30-y,wood)
    diamond(x,y+5,4,8,steel)
    box(x-2,y+11,5,2,gold[3])
}
trim(0,20,40,steel)
trim(0,28,40,wood)
for(const x of [4,12,28,36])diamond(x,22,1,2,gold)
diamond(20,24,7,9,gold)
diamond(20,24,5,7,red)
line(20,20,20,28,gold[5])
line(17,23,23,23,gold[5])
atlas.save(new URL('wall.png',output))
