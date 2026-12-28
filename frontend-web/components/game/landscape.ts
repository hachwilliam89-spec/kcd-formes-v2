import { sceneryFor, type Scenery } from './scenery'
import { paintScenery } from './sceneryArt'
import { type MapDef, mapIsBuildable, mapIsCorridor } from './maps'
import { TOP_RESERVED_ROWS } from './constants'

// Même échelle pour la carte de sélection et le terrain. Le dessin du sol est
// calculé une fois à la création de la scène, à deux pixels écran par point.
const palettes = {
    spring: ['#29473d','#355943','#406e48','#52834b','#70a154','#94bd60','#30433d','#755745','#96735b','#b48d69','#c49b77','#e6c690'],
    autumn: ['#4c3738','#624337','#7c5035','#985e35','#b97638','#cf9140','#472d35','#67433a','#855544','#9e7059','#b98560','#d7a164'],
    desert: ['#733d38','#8e5039','#a3613b','#bd7946','#d79051','#e8a659','#7a4338','#a05e40','#c88b54','#e3ad69','#f2c382','#ffd994'],
    snow: ['#415477','#596e92','#7897b6','#96bad2','#bddce4','#e5f4ed','#35425d','#52607a','#6e7587','#8d8993','#a6999b','#d4cacc'],
}
const leaves = [
    ['#48263f','#883753','#ba4d6b','#df6986','#f998a0','#ffd6c0'],
    ['#46232c','#76262a','#ab3828','#d45323','#fc8127','#ffbb49'],
    ['#313039','#2d4940','#336449','#47834b','#80a549','#b4c763'],
    ['#252a48','#303e5a','#38566b','#527886','#8fbccf','#e3f7fa'],
]
type Canopy = (x: number, y: number, kind: number, seed: number) => void

function noise(seed: number) {
    return () => {
        seed = (Math.imul(seed,1664525) + 1013904223) >>> 0
        return seed / 4294967296
    }
}
function brushes(ctx: CanvasRenderingContext2D) {
    const rect=(x:number,y:number,w:number,h:number,c:string)=>{
        ctx.fillStyle=c
        ctx.fillRect(Math.round(x),Math.round(y),w,h)
    }
    const oval=(x:number,y:number,w:number,h:number,c:string)=>{
        for(let i=-h;i<=h;i++){
            const r=Math.round(w*Math.sqrt(1-(i/(h+.35))**2))
            rect(x-r,y+i,r*2+1,1,c)
        }
    }
    return { rect, oval }
}

/** Couronne indépendante du tronc pour le petit décalage de parallaxe. */
export function paintCanopy(ctx: CanvasRenderingContext2D, kind:number, seed:number) {
    const random=noise(seed), p=leaves[kind], {rect,oval}=brushes(ctx)
    if(kind===3){
        for(let k=0;k<4;k++){
            const w=10-k*2, bottom=26-k*5
            for(let d=-w;d<=w;d++){
                const y=bottom-Math.round(Math.abs(d)*.23)+Math.floor(2*random())
                const top=bottom-11+Math.round(Math.abs(d)*.72)
                rect(16+d,top,1,y-top+2,p[0])
                rect(16+d,top,1,y-top,p[d>1?1:2])
                rect(16+d,top,1,2+Math.floor(random()*3),p[4])
                if(d<3 || random()>.5)rect(16+d,top,1,2,p[5])
            }
        }
        rect(16,0,1,3,p[5])
    } else if(kind===2) {
        for(let n=0;n<9;n++){
            const a=n*Math.PI*2/9
            for(let t=13;t>=0;t--){
                const x=16+Math.cos(a)*t, y=19+Math.sin(a)*t*.67-Math.sin(t*.25)*6+t*.17
                const w=t>9?2:3
                rect(x-1,y, w,4,p[0]);rect(x-1,y,w,2,p[3])
                if(t%3)rect(x,y-1,2,1,p[n%2?5:4])
            }
        }
        oval(16,21,2,2,'#633431')
    } else {
        for(const [x,y,w] of [[15,19,10],[9,17,7],[23,16,7],[17,13,8],[10,10,5],[21,10,6],[15,7,5]]){
            oval(x,y+1,w,w-1,p[0]);oval(x,y,w-1,w-1,p[1])
            for(let n=0;n<18;n++){
                const a=(random()-.5)*w*1.35, b=(random()-.5)*w*1.22
                const shade=Math.max(2,Math.min(4,Math.round(3-(a+b)/w)))
                oval(x+a,y+b,2,2,p[shade])
                if(random()>.33)rect(x+a-1,y+b-2,2,1,p[shade+1])
            }
            rect(x-2,y-w,3,2,p[5])
        }
    }
}

export function paintLandscape(ctx:CanvasRenderingContext2D, map:MapDef, crown?:Canopy, animate?:(prop:Scenery)=>void) {
    const kind = map.biome==='snow'?3:map.biome==='desert'?2:map.biome==='autumn'?1:0
    const winter=kind===3, sand=kind===2
    const p=palettes[map.biome==='prairie'?'spring':map.biome]
    const random=noise(717+kind*51), pick=(n:number)=>Math.floor(random()*n)
    const w=map.width*20, h=map.height*20, {rect,oval}=brushes(ctx)
    ctx.imageSmoothingEnabled=false
    rect(0,0,w,h,p[3])
    // Masses tonales et touches de pinceau en escalier, jamais de bruit par pixel.
    for(let i=0;i<490;i++){
        const x=pick(w),y=pick(h),r=4+pick(18)
        oval(x,y,r,Math.floor(r*.6),p[2+pick(3)])
    }
    for(let i=0;i<2900;i++){
        const x=pick(w),y=pick(h),v=2+pick(4)
        rect(x,y,2+pick(4),1,p[v])
        if(!sand && !winter && random()<.48){
            rect(x+1,y-2,1,2,p[5]);rect(x+3,y-1,1,1,p[4])
        } else rect(x-1,y+1,2,1,p[v-1])
    }
    const water=new Set(map.water.map(c=>c.x+','+c.y))
    for(const {x,y} of map.water){
        const u=x*20,v=y*20
        rect(u,v,20,20,'#276481')
        for(let i=0;i<10;i++)rect(u+pick(16),v+pick(20),2+pick(4),1,random()>.5?'#327c96':'#255675')
        for(const [a,b] of [[1,0],[0,1],[-1,0],[0,-1]]){
            if(water.has((x+a)+','+(y+b)))continue
            for(let j=0;j<20;j++){
                const px=u+(a===0?j:a>0?19:0),py=v+(b===0?j:b>0?19:0)
                for(let z=0;z<4;z++)rect(px-a*z,py-b*z,1,1,['#274854','#39969e','#48aaac','#307d94'][z])
                if(random()<.4)rect(px-a*2,py-b*2,1,1,'#93d1c5')
            }
        }
        if(random()<.28){
            oval(u+10,v+9,3,2,'#387452');rect(u+8,v+8,4,1,'#94bf71')
            rect(u+9,v+6,3,2,'#ffbfc1');rect(u+10,v+5,1,2,'#fff2e1')
        }
    }
    // Masque construit uniquement sur les cases du couloir envoyées par le serveur.
    const roads=new Uint8Array(w*h)
    for(const cell of map.path.corridorCells){
        const {x,y}=cell
        const n=[-1,1].map(s=>mapIsCorridor(map,x,y+s))
        const e=[-1,1].map(s=>mapIsCorridor(map,x+s,y))
        for(let j=0;j<20;j++)for(let i=0;i<20;i++){
            const d=Math.min(j,19-j)+Math.min(i,19-i)
            if(!n[+(j>=10)]&&!e[+(i>=10)]&&d<5)continue
            roads[(y*20+j)*w+x*20+i]=1
        }
    }
    for(let y=0;y<h;y++)for(let x=0;x<w;x++){
        const q=y*w+x
        if(!roads[q])continue
        let band=16
        for(let i=1;i<=16;i++)if(x<i||x+i>=w||!roads[q-i]||!roads[q+i]||!roads[q-w*i]||!roads[q+w*i]){
            band=i-1;break
        }
        let color=p[9]
        const ripple=Math.sin(x*.09+y*.045)+Math.sin(y*.19-x*.031)
        if(band===0)color=p[6]
        else if(band===1)color=p[7]
        else if(band===2)color=(x+y)%8===0?p[6]:p[8]
        else if(band===3)color=(x+y)%8===0?p[7]:p[10]
        else {
            const row=Math.floor(y/5)
            const a=(x+row%2*4)%9, b=y%5
            const seed=(Math.floor((x+row%2*4)/9)*37+row*13)%17
            // Accotements pavés, milieu usé par les chariots.
            const worn = band + ripple*3 > 12
            if (worn && ripple > .48) color=p[10]
            if(seed < (worn ? 3 : 12)) {
                if((b===4 && a<8)||(a===8 && b<4))color=p[8]
                else if(b===0 && a>0 && a<7)color=p[10]
                else if(seed===4)color=p[10]
            }
        }
        if(band>=4 && band<9 && random()<.09)color=p[7+pick(4)]
        if(band>3 && band<8 && ripple>1.3 && random()<.32) color=p[2+pick(3)]
        if(random()<.018)color=p[8+pick(4)]
        rect(x,y,1,1,color)
    }
    // Graviers et fragments de saison dans les joints de la bordure.
    for(let i=0;i<1900;i++){
        const x=pick(w-6)+3, y=pick(h-6)+3, q=y*w+x
        if(!roads[q] || (roads[q-7] && roads[q+7] && roads[q-w*7] && roads[q+w*7]))continue
        const hue=sand?p[11]:leaves[kind][pick(3)+3]
        rect(x-1,y+1,3,1,p[7])
        rect(x,y,2,1,hue)
        if(random()<.5)rect(x+2,y-1,1,1,hue)
    }
    if (sand) paintTempleRoad(ctx,roads,w)
    if (map.biome==='autumn') {
        // Des amoncellements de feuilles pris entre les pavés.
        const gust=noise(397)
        for(let i=0;i<240;i++){
            const x=Math.floor(gust()*w),y=Math.floor(gust()*h),q=y*w+x
            if(!roads[q] || (roads[q-10] && roads[q+10] && roads[q-w*10] && roads[q+w*10]))continue
            for(let j=0;j<8;j++){
                const u=x+Math.round(gust()*15)-7,v=y+Math.round(gust()*9)-4
                if(u<0 || u>=w-2 || !roads[v*w+u])continue
                rect(u-1,v+1,3,1,'#72333999')
                rect(u,v,2,1,['#ae422c','#d56332','#ed9c42'][j%3])
                if(j%2)rect(u,v-1,1,1,'#ffc471')
            }
        }
    }
    if(map.lake){
        const x=map.castle.x*20+10, y=map.castle.y*20+12
        for(const [dy,r,c] of [[4,32,6],[2,31,7],[0,30,10],[-1,28,8]]){
            oval(x,y+dy,r,9,p[c])
        }
        for(let i=-2;i<=2;i++)rect(x-9,y+8+i*2,19,1,p[10])
    }
    for(const {x,y} of map.path.corridorCells){
        const u=x*20,v=y*20
        if(map.lake && x>=map.lake.x0 && x<=map.lake.x1 && y>=map.lake.y0 && y<=map.lake.y1 && Math.abs(y-map.castle.y)>1){
            for(let j=0;j<20;j+=4){
                rect(u,v+j,20,4,'#58343a');rect(u,v+j,19,3,'#b3754d')
                rect(u+1,v+j,18,1,'#efb568');rect(u+3+pick(7),v+j+2,5,1,'#935043')
            }
            for(const a of [-1,1])if(!mapIsCorridor(map,x+a,y)){
                const b=u+(a>0?19:0)
                rect(b-1,v-1,3,22,'#502f38');rect(b,v-1,1,21,'#dc9e61')
                for(const t of [v,v+17]){ rect(b-2,t,5,4,'#452738');rect(b-1,t,3,2,'#efc477') }
            }
        }
    }
    // Réserver l'emprise de chaque scène avant de planter les arbres.
    const scenery = sceneryFor(map)
    if(winter) {
        // Les traces partent des seuils. Elles restent sur la neige libre.
        for(const hut of scenery.filter(s=>s.kind==='chalet')){
            for(let i=0;i<21;i++){
                const u=hut.x+13-i*2, v=hut.y+37+Math.round(4*Math.sin(i/4))+(i%2)*2
                const a=Math.floor(u/20), b=Math.floor(v/20)
                if(u<1 || mapIsCorridor(map,a,b) || mapIsBuildable(map,a,b) || water.has(a+','+b))break
                rect(u,v,2,2,'#4869969c');rect(u,v+2,2,1,'#d7f0f3')
            }
        }
    }
    const occupied = (x:number,y:number,w:number,h:number) =>
        scenery.some(s => s.x < x+w && s.x+s.w > x && s.y < y+h && s.y+s.h > y)
    for(let y=0;y<map.height;y++)for(let x=0;x<map.width;x++){
        if(mapIsCorridor(map,x,y)||water.has(x+','+y)||(y>=TOP_RESERVED_ROWS&&mapIsBuildable(map,x,y)))continue
        if([map.castle,...map.spawns].some(c=>Math.abs(x-c.x)<=1&&Math.abs(y-c.y)<=1))continue
        const u=x*20+8+pick(5),v=y*20+16+pick(4)
        const border=x===0||x===map.width-1||y===0||y===map.height-1
        if(random()>(border ? .84 : .62))continue
        if(occupied(u-8,v-15,17,18))continue
        oval(u,v,9,3,p[1])
        if(occupied(u-13,v-35,27,36)||(sand&&random()<.48)||random()<.19){
            const r=4+pick(5)
            for(let j=0;j<r;j++){
                rect(u-r+j*.6,v-j,2*r-j,1,p[0])
                rect(u-r+1+j*.6,v-j,Math.round(r*.9),1,p[2])
                rect(u+1,v-j,Math.max(1,r-j),1,p[1])
            }
            rect(u-r*.35,v-r,Math.floor(r*.85),2,p[5])
            continue
        }
        rect(u-2,v-14,5,15,'#352238');rect(u-1,v-14,2,13,'#935538')
        for(let j=0;j<8;j++){
            rect(u-j*.9,v-5-j,2,2,'#48273e');rect(u+j*.8,v-6-j,2,2,'#5d3839')
        }
        const seed=pick(100000)
        if(crown)crown(u,v,kind,seed)
        else {ctx.save();ctx.translate(u-16,v-34);paintCanopy(ctx,kind,seed);ctx.restore()}
        for(let i=0;i<9;i++)rect(u+pick(19)-9,v+pick(6)-2,1+pick(2),1,leaves[kind][pick(3)+3])
    }
    for(const prop of scenery){
        if(prop.animated && animate)animate(prop)
        else {
            ctx.save()
            ctx.translate(prop.x,prop.y)
            if (prop.flip) { ctx.translate(prop.w,0); ctx.scale(-1,1) }
            paintScenery(ctx,prop)
            ctx.restore()
        }
    }
}

// Mosaïques rasantes dans le pavage. Les tesselles manquantes laissent
// transparaître les pierres du chemin, surtout là où le sable s'accumule.
function paintTempleRoad(ctx:CanvasRenderingContext2D, roads:Uint8Array, width:number) {
    const random=noise(402)
    const bronze='#984a35', jade='#396e68', light='#ffefae'
    function tile(x:number,y:number,c:string) {
        const q=y*width+x
        if(x<3 || x>=width-3 || !roads[q] || !roads[q-4] || !roads[q+4] ||
            !roads[q-width*4] || !roads[q+width*4])return
        const erosion=Math.sin(x*.31+y*.15)+Math.sin(y*.34-x*.08)
        if(erosion>1.75 || random()<.09)return
        ctx.fillStyle=c
        ctx.fillRect(x,y,1,1)
    }
    ctx.save()
    ctx.globalAlpha=.48
    for(const [cx,cy,r] of [[350,70,19],[50,270,19],[350,170,13],[50,170,13],[213,170,18]]){
        // Disque solaire à douze rayons, entouré de deux rangs de faïence.
        for(let y=-r;y<=r;y++)for(let x=-r;x<=r;x++){
            const d=Math.hypot(x,y*1.16)/r
            const a=Math.atan2(y*1.16,x)*12
            if(d>1)continue
            if(d>.92 || (d>.7 && d<.75) || Math.abs(d-.33)<.05)tile(cx+x,cy+y,bronze)
            else if(d>.77 && Math.sin(a*2)>.1)tile(cx+x,cy+y,Math.cos(a)>0?jade:light)
            else if(d<.26)tile(cx+x,cy+y,y<0?light:bronze)
            else if(d>.39 && d<.5+.16*Math.cos(a))tile(cx+x,cy+y,jade)
        }
        if(cx!==213)continue
        for(const side of [-1,1]){
            for(let i=0;i<42;i++){
                const x=cx+side*(i+19),top=cy-6-Math.floor(i/6)
                const length=17-Math.floor(i/3)
                for(let j=0;j<length;j++){
                    if(j===0 || j===3 || j===length-1)tile(x,top+j,bronze)
                    else if(j===1 || j===2)tile(x,top+j,light)
                    else if((i+Math.floor(j/2))%6<4)tile(x,top+j,jade)
                }
            }
        }
    }
    // Fragments de la frise des murs, à demi enfouis sur les bas-côtés.
    for(const [x,y,n] of [[61,46,74],[237,87,68],[114,146,34],[269,187,78],[74,246,64],[222,287,103]]){
        for(let i=0;i<n;i++)for(let j=0;j<7;j++){
            const d=Math.abs(i%8-4)+Math.abs(j-3)
            if(j===0 || j===6)tile(x+i,y+j,bronze)
            else if(d===3 || d===2)tile(x+i,y+j,jade)
            else if(d<2)tile(x+i,y+j,light)
        }
    }
    ctx.restore()
}
