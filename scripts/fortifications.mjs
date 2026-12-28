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
const ink = '100f22', shadow = '0b0c21bc'
const stone = ['30283a','504559','74697a','a19a98','c8c0ab','f5dfb5']
const wood = ['372133','623336','8d4932','b86b39','dc9351','ffd389']
const gold = ['522934','91512c','c27c32','eea93c','ffdb73','fff2bc']
const steel = ['1e2039','303557','4d6188','829ec2','c8e5fa','ffffff']
const azure = ['0d193f','15358c','1553bb','2389ec','6fdafa','e2ffff']
const red = ['441232','991838','d42139','ff3c39','ff8461','fff0b7']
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
function crenels(x,y,w,p) {
    trim(x,y+4,w,tier===3?gold:steel)
    for(let i=0;i<w-4;i+=6) {
        box(x+i,y,5,6,ink)
        box(x+i+1,y+1,3,4,p[2])
        box(x+i+1,y+1,2,3,p[4])
        px(x+i+1,y+1,p[5])
        weather(x+i+1,y+1,3)
    }
}
function archer(){
    const m=mount
    if(tier===1){
        flag(9,8,1,red,true)
        line(9,21,9,29,gold[3])
        for(const x of [10,25])column(x,33,6,29,wood)
        for(const s of [-1,1]){
            for(let d=-1;d<=1;d++)line(20-8*s,42+d,20+8*s,58+d,wood[d+2])
        }
        for(const x of [10,25]){
            for(const y of [42,56]) {
                box(x-1,y,8,4,wood[0])
                for(const dy of [0,2])line(x-1,y+dy+1,x+6,y+dy,gold[3])
            }
        }
        lantern(12,39,fire)
        box(17,45,6,17,ink)
        for(let y=46;y<=60;y+=3)box(18,y,4,1,wood[4])
        for(let i=0;i<6;i++)column(5+i*5,m-2,5,13,wood)
        trim(4,m+6,32,steel)
        // Volets émaillés et écu à chevron, bien distincts du chêne.
        for(const x of [6,29]){
            box(x,29,5,6,azure[2])
            box(x,29,2,6,azure[4])
            box(x,29,5,1,steel[5])
        }
        banner(20,37,13,azure)
        for(const x of [10,25])box(x,58,6,2,steel[4])
        weather(5,m-2,29)
    } else {
        const royal=tier===3
        flag(12,royal?4:8,1,red,royal)
        if(royal)flag(28,6,-1,red,true)
        masonry(9,m,23,61-m,stone)
        trim(7,57,27,steel)
        if(royal)for(const x of [8,32])turret(x,31,29,blue)
        else for(const x of [9,27])column(x,33,5,27,steel)
        arch(20,48,13,wood)
        for(const x of [15,25])lantern(x,39,fire)
        trim(7,m+9,27,royal?gold:steel)
        box(5,m+3,31,8,ink)
        masonry(6,m+2,29,9,stone)
        crenels(4,m-1,33,stone)
        banner(20,m+7,royal?16:13,azure)
        if(royal)for(const x of [8,32])banner(x,41,12,red)
    }
}
// Les arcs passent devant ou derrière le cristal selon la phase de rotation.
function mage(active) {
    const m=mount, h=m+11, crown=tier===3
    const gem=active?ice:blue
    masonry(10,h,21,59-h,blue)
    for(const x of [10,26]) column(x,h,5,59-h,steel)
    trim(7,56,27,steel)
    trim(6,59,29,tier>1?gold:blue)
    arch(20,47,12,blue)
    box(19,50,2,7,ice[2])
    if(tier>1)for(const x of [7,33]){
        column(x-3,h+4,7,54-h,blue)
        trim(x-4,h+5,9,gold)
        diamond(x,h,3,6,ice)
        if(crown)banner(x,h+11,16,blue)
    }
    for(let i=0;i<5;i++){
        const w=5+i*2
        box(20-w,h+4-i*2,w*2+1,3,ink)
        box(21-w,h+4-i*2,w*2-1,2,i%2?steel[2]:blue[3])
    }
    trim(6,h-4,29,crown?gold:steel)
    weather(7,h-4,27)
    for(const s of [-1,1]){
        for(let i=0;i<9;i++){
            const x=20+s*(7+Math.round(4*Math.sin(i*.35)))
            box(x-1,m+8-i,4,3,ink)
            px(x,m+9-i,gold[3]);px(x+1,m+9-i,gold[1])
        }
    }
    const bob=Math.round(Math.sin(phase)*(active?2:1))
    const y=m-2+bob
    const r=4+tier
    oval(20,y,r+3,r+4,active?'48faff74':'a478fb54')
    if(crown) {
        for(let a=0;a<64;a++){
            const t=a*Math.PI/32
            px(20+14*Math.cos(t),y+9*Math.sin(t),a%4===0?gold[4]:gold[1])
        }
        for(const x of [6,34])diamond(x,y,2,3,gold)
    }
    if(tier===1){
        oval(20,y,5,6,ink); oval(20,y,4,5,blue[2]); oval(19,y-1,3,4,gem[3])
        oval(18,y-2,1,1,ice[5]); px(21,y+2,ice[3])
    } else {
        diamond(20,y,r,r+3,gem)
        line(20,y-r,17,y,ice[4]);line(21,y+4,24,y,ice[2])
    }
    if(active)diamond(20,y,3,5,ice)
    if(tier>1||active)for(let i=0;i<3;i++){
        const a=phase+i*2*Math.PI/3
        const x=20+(r+6)*Math.cos(a), z=y+(crown?5:3)*Math.sin(a)-3*Math.cos(a)
        if(Math.sin(a)>0||Math.abs(x-20)>r)diamond(x,z,crown?2:1,2,ice)
    }
    diamond(20,h+4,4,6,gold)
    diamond(20,h+4,2,4,ice)
    for(let i=0;i<tier+1;i++)twinkle(8+i*8,y-7+i%2*4,i*4,ice)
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
function catapult(){
    const m=mount
    const p=tier===1?wood:steel
    if(tier>1){
        masonry(9,m,23,60-m,stone)
        trim(6,56,29,steel)
    }
    if(tier===3){
        flag(12,9,-1,red,true)
        for(const x of [6,33]){
            column(x-3,31,7,26,steel)
            brazier(x,32)
        }
    }
    for(const s of [-1,1]){
        for(let d=-3;d<=3;d++){
            line(20+6*s+d,m-8,20+12*s+d,54,Math.abs(d)===3?ink:p[3-Math.sign(d)])
        }
        for(const y of [m-4,44,50])trim(20+s*(y>42?11:7)-4,y,8,tier===3?gold:steel)
        line(20+7*s,m-6,20+16*s,48,ink)
        line(20+7*s,m-5,20+16*s,49,wood[4])
    }
    trim(3,49,35,p)
    trim(4,53,33,wood)
    for(const x of [9,31]){
        wheel(x,54,6)
        diamond(x,54,3,3,steel)
        px(x,53,gold[5])
    }
    trim(5,m,31,tier===3?gold:steel)
    weather(6,m,29)
    for(const x of [11,29])wheel(x,m+1,4)
    if(tier<3){
        // Câbles du treuil, ferrures et lampe du contrepoids.
        for(const s of [-1,1]){
            line(20+s*8,m-11,20+s*14,49,ink)
            line(20+s*7,m-10,20+s*13,49,gold[3])
            diamond(20+s*8,m-10,2,3,tier===2?gold:steel)
        }
        if(tier===1)lantern(20,53,fire)
        else { brazier(6,42); brazier(34,42) }
    }
    if(tier>1){
        diamond(20,52,5,8,tier===3?gold:steel)
        diamond(20,52,3,5,fire)
        twinkle(20,50,2,fire)
    }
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
function ballista(){
    const m=mount
    const p=tier===1?wood:tier===2?steel:jade
    masonry(9,m+4,23,54-m,p)
    trim(6,57,29,tier===3?gold:steel)
    for(const x of [8,28])column(x-1,m+7,6,51-m,p)
    for(let i=0;i<3;i++){
        box(14,44+i*4,13,4,ink)
        box(15,45+i*4,11,2,p[3])
        line(16,45+i*4,24,45+i*4,p[4])
    }
    if(tier!==3)for(const s of [-1,1]) {
        column(18+s*12,m-3,5,19,steel)
        diamond(20+s*12,m-3,2,5,tier===2?gold:steel)
    }
    trim(5,m+4,31,tier===3?gold:steel)
    weather(7,m+4,27)
    if(tier===3) {
        banner(20,42,16,jade)
        for(const s of [-1,1]){
            dragon(20+13*s,m+14,s)
            twinkle(20+13*s,m+14,4,fire)
        }
    } else {
        diamond(20,40,4,6,tier===1?steel:gold)
        for(const s of [-1,1]){
            twinkle(20+s*12,m-4,s*3+4,tier===1?steel:gold)
            if(tier===2)banner(20+11*s,43,12,blue)
            else banner(20+s*11,44,12,jade)
        }
    }
}
// Armement. La pointe regarde vers le nord, le pivot est au pixel (20, 32).
function bow(heavy){
    const kick=[0,3,5,3,1,0,0,0,0,0,0,0][frame]
    const y=30+kick, span=(heavy?11:8)+tier*2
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
    const y=19-tier+recoil
    const p=tier===1?wood:tier===2?steel:gold
    column(17,y,7,43-y,wood)
    box(15,39,11,7,ink);trim(15,40,11,p)
    diamond(20,33,5,4,p)
    oval(20,y,6,6,ink);oval(20,y,5,5,p[2])
    oval(20,y,4,4,wood[0])
    if(frame===0||frame>=7){
        oval(20,y,3,3,steel[2]);oval(19,y-1,2,1,steel[4])
        if(tier===3){
            for(let i=0;i<3;i++)line(18+i*2,y-1,17+i*2,y-7-(i+frame)%3,fire[2+i])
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
// Contre-jour dessiné dans la planche, sans filtre temps réel. On ne
// borde ni les grains de saison ni les lueurs transparentes du cristal.
function rimLight(weapon=false) {
    const mask=new Uint8Array(width*height)
    for(let y=0;y<height;y++)for(let x=0;x<width;x++)
        mask[y*width+x]=Number(atlas.pixels[offset+y*atlas.stride+4*x+3]===255)
    const solid=(x,y)=>x>=0 && x<width && mask[y*width+x]===1
    for(let y=0;y<height;y++)for(let x=0;x<width;x++) {
        if(solid(x,y))continue
        const above=solid(x,y-1),below=solid(x,y+1)
        const left=solid(x-1,y),right=solid(x+1,y)
        if(!above&&!below&&!left&&!right)continue
        // Éviter les traits dans les fentes des archères et les rayons de roue.
        if((above&&below)||(left&&right))continue
        if(below&&!solid(x,y-2))px(x,y,weapon?'fff2be':'fff1c8')
        else if(right&&!solid(x-2,y))px(x,y,weapon?'aed8eb':'c8ebff')
        else if(!weapon && (above||left))px(x,y,'161532')
    }
}

// Socle en ardoise et face éclairée. Les pieds restent sur leur case.
function footing() {
    oval(20,59,19,4,shadow)
    box(4,58,33,5,ink)
    box(2,59,37,3,ink)
    box(5,58,31,3,steel[2])
    box(5,59,31,1,steel[4])
    box(7,61,27,1,steel[1])
    for(const x of [6,31])box(x,60,4,2,gold[3])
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
                footing()
                if(type==='ARCHER')archer()
                if(type==='MAGE')mage(active)
                if(type==='CATAPULT')catapult()
                if(type==='BALLISTA')ballista()
                rimLight()
                climate()
                if(tier===3)twinkle(10,38,4,gold)
            }
            base(false)
            offset+=12*height*atlas.stride
            if(type==='MAGE')base(true)
            else {
                if(type==='CATAPULT')sling()
                else bow(type==='BALLISTA')
                rimLight(true)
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
