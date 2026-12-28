// Dessins originaux War Seasons. Relancer avec node scripts/bestiaire.mjs.
// Vue de trois quarts à droite. Les pieds sont à (32,55), avant retournement.
// Les articulations et le point d'émission des sorts sont calculés ensemble.
import { troop } from './troupes.mjs'
import { knight } from './chevalier.mjs'
import { mkdirSync, writeFileSync } from 'node:fs'
import { sheet, brushes, ink, wood, gold, steel, red, jade, blue, ice, fire } from './pixel.mjs'

const output = new URL('../frontend-web/public/bestiary/',import.meta.url)
mkdirSync(output,{recursive:true})
const leaf=['192339','284235','467137','81ac3b','badb58','fff1af']
const moss=['161f2b','283e44','46645c','78915d','b8bf79','ffe4a0']
const basalt=['20192f','392b43','645064','8f7272','b69881','ecd2a2']
const rime=['142342','26456c','377f9b','6ab7ce','b6e5ec','f5fffb']
const plum=['15132d','292145','433864','7559a3','bda6eb','fce5ff']
const royal=['1d1629','31203d','513251','932940','dc4637','ffaf51']
const types = {
    BOSS_WARLORD:[86,royal,fire],
}
const size=64, walk=12, death=10, attack=10, frames=walk+death+attack
const target={}
const {px,box,line,oval,diamond}=brushes(size,size,target)
const {round,sin,cos,PI}=Math
const meta={types:{}}

function poly(c,...v){
    const pts=v.map(([x,y])=>[round(x),round(y)])
    const rows=pts.map(p=>p[1])
    for(let y=Math.min(...rows);y<=Math.max(...rows);y++){
        const xs=[]
        pts.forEach(([x,a],i)=>{
            const [u,b]=pts[(i+1)%pts.length]
            if(y<Math.min(a,b)||y>Math.max(a,b))return
            if(a===b)xs.push(x,u)
            else xs.push(x+(u-x)*(y-a)/(b-a))
        })
        xs.sort((a,b)=>a-b)
        line(round(xs[0]),y,round(xs.at(-1)),y,c)
    }
}
function rod(x,y,u,v,r,c){
    const n=Math.ceil(Math.hypot(u-x,v-y))||1
    for(let i=0;i<=n;i++)oval(x+(u-x)*i/n,y+(v-y)*i/n,r,r,c)
}
function plate(x,y,w,h,p){
    // Facettes, ombre portée et reflet sur le chanfrein gauche.
    for(let j=-h;j<=h;j++){
        const r=w-Math.max(0,Math.abs(j)-h+Math.floor(h*.43))
        for(let i=-r;i<=r;i++){
            const light=i/w+.72*j/h
            const k=Math.abs(i)===r||Math.abs(j)===h?0:j===1-h||i===1-r?4:
                j>=h-2?1:light<-.84?4:light<-.22?3:light<.64?2:1
            px(x+i,y+j,k?p[k]:ink)
        }
    }
    line(x-w+2,y-1,x-1,y-h+1,p[3])
    px(x-w+2,y-2,p[5])
}
function horn(x,y,u,v,w,p){
    const s=Math.sign(u-x)
    poly(ink,[x-w,y],[x+w,y+1],[u,v])
    poly(p[2],[x-w+1,y-1],[x+w-1,y],[u-s,v+2])
    line(x-w+1,y-2,u-s,v+2,p[4])
    line(x-1,y-1,u-s,v+2,p[3])
    px(u,v,p[5])
}
function cape(x,y,tail,r,p,t,hem){
    for(let i=0;i<=tail;i++){
        const a=i/tail
        const u=x-i,v=round(y+a*(r-5)+sin(t-i*.33)*a*2)
        const h=round((1-a*.69)*r+2*sin(i*.74+t))
        box(u,v,1,h+1,ink)
        if(i>0 && i!==tail) {
            box(u,v+1,1,h-1,p[2+round(sin(i*.65+t))])
            px(u,v+1,p[4]);px(u,v+h-2,hem[3])
            if(i%6===1)px(u,v+h-3,hem[4])
        }
    }
}
function eye(x,y,s,c,closed){
    line(x-3*s,y-1,x+s,y+1,ink)
    line(x-3*s,y,x+s,y+2,ink)
    if(!closed){line(x-2*s,y+1,x,y+2,c);px(x-s,y+1,'fffcc6')}
}
function draw(type,p,accent,frame){
    const dead=frame>=walk&&frame<walk+death, hit=frame>=walk+death
    const f=hit?frame-walk-death:dead?frame-walk:frame
    const t=2*PI*f/(hit?attack:dead?death:walk)
    const fall=dead?Math.min(1,f/7):0
    const stomp=hit?[.92,1,1,.97,.88,.65,.32,0,-.12,.31][f]:0
    const stride=hit||dead?0:sin(t)
    const light=type==='GOBLIN'||type==='SAPEUR'
    const troll=type==='TROLL', frost=type==='CHARIOT', giant=troll||frost
    const crown=type==='BOSS_WARLORD'
    const orc=type==='ORC', sapper=type==='SAPEUR'
    const x=30+round(stomp*2-fall*3+stride), y=round((crown?33:giant?36:37)+
        (hit?3*stomp-2:dead?fall*5-3*sin(fall*PI):cos(t*2)))
    const w=giant?13:light?7:10
    const headX=x+round((giant?5:3)+fall*7),headY=y-(giant?14:13)+round(fall*8)
    const glow=frost?ice:fire
    let source=[x+10,y]
    oval(32,56,giant?20:light?13:16,3,'100e2188')
    oval(32,55,giant?14:10,2,'100e21a0')
    // Étoffes et accessoires du dos, puis jambes articulées.
    if(crown||light)cape(x-3,y-9,crown?22:15,crown?14:6,
        sapper?royal:red,t,gold)
    if(sapper){
        plate(x-9,y,8,10,wood)
        for(const v of [-6,4]){box(x-16,y+v,14,3,ink);line(x-15,y+v,x-4,y+v,steel[3])}
        line(x-14,y-11,x-16,y-15,ink)
        diamond(x-16,y-16,2+frame%2,3,fire)
    }
    if(frost||troll){
        for(let i=0;i<5;i++){
            const u=x-14+i*5,v=y-4-i
            horn(u,v,u-5-i%2*4,v-11-i%3*3,5,frost?ice:basalt)
        }
    }
    for(const s of [1,-1]){
        const u=round(x+s*(w*.55+stride*6+stomp*2)+(dead?s*6:0))
        const v=54-round(Math.max(0,s*cos(t))*(hit||dead?0:4))
        const boot=giant?5:light?3:4
        rod(x+s*4,y+6,u,v-3,boot,ink)
        rod(x+s*4,y+6,u,v-3,boot-1,giant?p[1]:wood[1])
        plate(u,v-5,boot,3,giant?p:steel)
        plate(u+1,v,boot+1,2,light?wood:p)
        line(u-boot+2,v-1,u+1,v-1,crown?gold[4]:p[3])
    }
    const reach=round(giant?14:11)
    plate(x+reach,y-4,giant?7:5,6,p)
    const farX=x+reach+3,farY=y+3+round(stride*3)
    plate(farX,farY,giant?6:4,5,p)
    if(!giant&&!light)diamond(farX,farY,2,3,gold)
    plate(x,y,w,giant?11:10,giant?p:light?wood:steel)
    // Cuirasse en rangs décalés, ceinture et fermoir.
    for(let j=0;j<3;j++){
        const v=y-7+j*4
        line(x-w+2,v,x+2,v+3,ink);line(x+2,v+3,x+w-1,v,ink)
        line(x-w+3,v,x+2,v+2,giant?p[3]:steel[3])
        if(crown)line(x+2,v+2,x+w-2,v-1,gold[3])
    }
    for(let i=0;i<5;i++) {
        const u=x-w+2+round((w*2-4)*i/4),v=y+6+(i%2)
        box(u-1,v,4,6,ink);box(u,v,2,5,crown?red[2]:p[1]);px(u,v+4,gold[2])
    }
    box(x-w+1,y+4,2*w-1,4,ink);box(x-w+1,y+5,2*w-1,2,wood[2])
    diamond(x+3,y+6,3,3,gold)
    if(giant||crown)diamond(x+4,y-2,3,5,glow)
    if(troll){
        for(let i=0;i<3;i++)line(x-9+i*3,y-4+i*2,x-6+i*3,y-2+i*2,fire[2])
    }
    // Tête : silhouettes distinctes, regard orienté vers la cible.
    const a=headX,b=headY
    if(crown){
        for(let i=-2;i<=2;i++)horn(a+i*4,b-6,a+i*6,b-15+Math.abs(i)*2,4,gold)
        plate(a,b,10,10,basalt)
        for(const s of [-1,1]){
            horn(a+s*8,b-1,a+s*16,b-12,4,fire)
            plate(a+s*8,b+3,3,6,royal)
            line(a+s*7,b+1,a+s*9,b+6,gold[3])
        }
        poly(ink,[a-8,b-3],[a+9,b-3],[a+5,b+9],[a-2,b+9])
        for(let j=-1;j<3;j++)line(a+j*2,b+4,a+j*2,b+7,steel[2])
        for(const s of [-1,1]){
            line(a+1,b-2,a+1+s*8,b-5,gold[4])
            eye(a+1+s*4,b-1,-s,glow[3],fall>.3)
        }
        line(a+1,b-6,a+1,b+3,gold[3])
        diamond(a+1,b-6,3,4,glow)
        for(let i=0;i<5;i++){
            const u=a-8+i*4,v=b-10-Math.round(3*Math.sin(i+t))
            px(u,v,fire[4]);px(u,v-2,fire[2])
        }
    }else if(sapper){
        plate(a-1,b,11,11,royal)
        poly(ink,[a-11,b-6],[a-8,b-14],[a+4,b-10],[a,b-3])
        line(a-7,b-13,a+2,b-10,red[3])
        plate(a+2,b+1,9,7,steel)
        for(const s of [-1,1]){
            const u=a+2+s*5
            oval(u,b,5,5,ink);oval(u,b,4,4,gold[2]);oval(u,b,3,3,fire[1])
            box(u-2,b-2,4,3,fire[3]);px(u-1,b-2,gold[5])
        }
        plate(a+3,b+6,4,4,steel)
        for(const i of [1,3,5])line(a+i,b+5,a+i,b+7,ink)
    }else{
        const r=giant?11:10
        plate(a,b,r,10,p)
        if(giant){
            for(const s of [-1,1]){
                const u=a+s*8
                horn(u,b-2,u+s*7,b-14,4,frost?ice:wood)
                plate(u,b+4,4,6,p)
                line(u-2,b+2,u,b+6,glow[2]);px(u,b+5,glow[4])
            }
            for(let i=-1;i<=1;i++)horn(a+i*5,b-5,a+i*6-1,b-14+Math.abs(i)*3,4,frost?rime:basalt)
        }else{
            for(const s of [-1,1]){
                const u=a+s*8
                poly(ink,[u,b-4],[u+s*(orc?9:13),b-7],[u+s*5,b+5],[u,b+5])
                poly(p[3],[u,b-3],[u+s*(orc?7:10),b-5],[u+s*4,b+3],[u,b+2])
                line(u,b-1,u+s*5,b-3,p[1])
                px(u+s*4,b+4,gold[4]);px(u+s*4,b+5,gold[2])
            }
            if(orc){
                for(let i=0;i<5;i++)horn(a-7+i*3,b-7,a-12+i*4,b-14-i%2*3,4,red)
                box(a-8,b-8,17,3,ink);line(a-7,b-8,a+7,b-8,steel[3])
            }else{
                box(a-10,b-6,21,4,red[1]);line(a-9,b-6,a+9,b-6,red[3])
                cape(a-8,b-6,12,4,red,t,red);diamond(a+2,b-5,2,3,gold)
            }
        }
        const closed=dead||f===9&&!hit
        for(const s of [-1,1]){
            const u=a+2+s*5
            line(u-s*3,b-1,u+s*3,b-3,ink)
            eye(u,b-1,-s,glow[4],closed)
            px(u,b+3,p[1])
        }
        plate(a+3,b+3,2,2,p)
        if(light){
            poly(ink,[a-8,b+4],[a+9,b+5],[a+3,b+12],[a-7,b+8])
            line(a-7,b+5,a+3,b+8,red[2]);line(a+3,b+8,a+8,b+6,red[3])
        }else{
            plate(a+2,b+8,8,4,p)
            line(a-4,b+6,a+8,b+6,ink)
            for(const s of [-1,1]){
                const u=a+2+s*6
                horn(u,b+8,u+s,b+2,2,frost?ice:gold)
                if(frost)horn(u,b+10,u-2,b+17,3,rime)
            }
        }
    }
    // Le bras proche tient l'arme. Sur le colosse, la paume reste ouverte
    // durant le souffle et ne revient pas en position de marche entre les tirs.
    const sx=x-w+1,sy=y-4
    const metal=giant?p:crown?plum:steel
    plate(sx,sy,giant?8:6,giant?7:5,metal)
    if(!light) {
        for(let i=0;i<3;i++){
            const u=sx-5+i*4
            horn(u,sy-3,u-3,sy-9-i%2*3,2,frost?ice:troll?basalt:gold)
        }
        line(sx-5,sy+2,sx+3,sy+4,giant?p[4]:gold[3])
        diamond(sx-2,sy,2,3,giant?glow:gold)
    }
    const raise=hit?1-stomp:0
    const hx=round(x-6+stomp*10-stride*3),hy=round(y+6-raise*(crown?2:6)+stride*2)
    const elbowX=sx-2,elbowY=round(y+6-raise*4)
    for(const [r,c] of [[4,ink],[3,metal[1]],[2,metal[2]]]){
        rod(sx,sy+3,elbowX,elbowY,r,c)
        rod(elbowX,elbowY,hx,hy,r,c)
    }
    line(elbowX,elbowY-2,hx,hy-2,metal[4])
    if(frost||crown){
        const u=round(x+17+stomp*3),v=round(y+1-7*stomp+2*sin(t))
        rod(x+11,y+2,u,v,5,ink);rod(x+11,y+2,u,v,4,metal[2])
        plate(u,v,5,5,metal)
        for(let i=0;i<3;i++){
            const tip=v-5+i*5
            line(u+2,v-3+i*3,u+6,tip,ink)
            line(u+2,v-4+i*3,u+6,tip-1,frost?ice[4]:gold[4])
        }
        source=[u+5,v]
        if(hit){
            for(let i=0;i<6;i++){
                const angle=t+PI*i/3
                px(u+5+5*cos(angle),v+7*sin(angle),glow[3])
            }
            diamond(u+5,v,3,4,glow)
        }
        if(crown){
            // Sceptre enflammé, fourche d'or et contrepoids de cristal.
            const tx=hx-8,ty=hy-22
            rod(hx+3,hy+10,tx,ty,1,ink);line(hx+3,hy+10,tx,ty,gold[3])
            for(const s of [-1,1])horn(tx+2*s,ty+3,tx+6*s,ty-6,3,gold)
            diamond(tx,ty-2,3,6,fire)
            diamond(hx+3,hy+10,2,3,gold)
        }else{
            for(let i=0;i<3;i++)horn(elbowX+3*i,elbowY-2,elbowX+3*i-4,elbowY-10+i,3,ice)
        }
    }else{
        const len=troll?18:light?15:18
        const angle=dead ? .12 : hit ? -1.5+stomp*1.72:-.17+.12*sin(t)
        const dx=cos(angle),dy=sin(angle)
        const u=round(hx+len*dx),v=round(hy+len*dy)
        source=[u,v]
        rod(hx-5*dx,hy-5*dy,u,v,2,ink)
        rod(hx-4*dx,hy-4*dy,u,v,1,wood[2])
        line(hx-4*dx,hy-1-4*dy,u,v-1,wood[4])
        if(troll){
            plate(u,v,6,8,basalt)
            for(const s of [-1,1]){
                box(u-7,v+s*6-1,15,3,ink)
                box(u-6,v+s*6-1,13,2,steel[2])
                line(u-5,v+s*6-1,u+4,v+s*6-1,steel[4])
            }
            diamond(u,v,4,5,fire)
            line(u,v-2,u-2,v,fire[5]);line(u-2,v,u+1,v,fire[5])
        }else if(orc||sapper){
            for(const s of [-1,1]){
                const tx=u+s*(sapper?0:3),ty=v+s*(sapper?8:9)
                poly(ink,[u-4,v],[u+5,v],[tx+2,ty],[tx-5,ty+s])
                poly(steel[2],[u-3,v],[u+4,v],[tx+1,ty-s],[tx-4,ty])
                line(u+4,v,tx+1,ty-s,steel[5]);line(u+3,v,tx,ty-s,steel[4])
                if(!sapper)line(u,v+s,tx-3,ty-s,red[2])
            }
            diamond(u,v,3,3,sapper?fire:gold)
        }else{
            const r=3
            const ax=hx+dx*4,ay=hy+dy*4
            const point=(k,s)=>[ax+dx*k-dy*s,ay+dy*k+dx*s]
            poly(ink,point(0,-r),point(len-6,-r),point(len,0),point(len-6,r),point(0,r))
            poly(steel[3],point(1,1-r),point(len-6,1-r),point(len-2,0),point(0,r-1))
            line(...point(1,1-r),...point(len-6,1-r),steel[5])
            line(...point(1,0),...point(len-2,0),steel[5])
            rod(...point(0,-r-2),...point(0,r+2),1,ink)
            line(...point(0,-r-2),...point(0,r+2),gold[3])
            diamond(ax,ay,2,3,jade)
        }
    }
    plate(hx,hy,4,4,giant?p:steel)
    line(hx-2,hy-1,hx+2,hy-1,metal[4])
    if(!light)line(hx-2,hy+1,hx+2,hy+1,metal[1])
    if(dead){
        // Érosion du contour en cendres, depuis le haut du casque.
        for(let j=0;j<size;j++)for(let i=0;i<size;i++){
            const k=(i*17+j*31+i*j*5)%37
            if(j+k*.65<(f-2)*13)px(i,j,'00000000')
        }
        if(f<9)for(let i=0;i<14;i++){
            const u=round(31+sin(7*i)*f*3),v=round(49-f*4+i%6*3)
            box(u,v,2,2,accent[(i+f)%5+1])
        }
    }
    return source
}

for(const [type,[display,p,accent]] of Object.entries(types)){
    const atlas=sheet(size*frames,size)
    target.atlas=atlas
    const origins=[]
    for(let i=0;i<frames;i++){
        target.offset=1+i*size*4
        const source=draw(type,p,accent,i)
        if(i>=walk+death)origins.push(source)
    }
    for(let i=0;i<frames;i++)for(let j=0;j<size;j++){
        for(const [x,y] of [[j,0],[j,size-1],[0,j],[size-1,j]]){
            if(atlas.pixels[y*atlas.stride+1+(i*size+x)*4+3]){
                throw Error([type,i,x,y].join(' '))
            }
        }
    }
    atlas.save(new URL(type+'.png',output))
    meta.types[type]={ size, walk, death, attack, display, columns:frames, foot:55, walkFps:12, attackFps:14, origins:[origins] }
}
// Douze colonnes pour éviter les textures de plus de 2048 pixels sur mobile.
// Chaque variante a ses propres points d'impact calculés à la pointe de l'arme.
function troupe(type,display,foot,walkFps,attackFps,drawPose){
    const size=96, columns=12, walk=24, death=12, attack=12
    const origins=[]
    for(let variant=0;variant<8;variant++){
        const atlas=sheet(size*columns,size*Math.ceil((walk+death+attack)/columns))
        const tips=[]
        let frame=0
        for(const [motion,count] of [['walk',walk],['die',death],['attack',attack]]){
            for(let i=0;i<count;i++,frame++){
                const {pixels,tip,clipped}=drawPose(i,variant,motion)
                if(clipped)throw Error([type,variant,motion,i,'hors cadre'].join(' '))
                const x=frame%columns*size, y=Math.floor(frame/columns)*size
                for(let row=0;row<size;row++){
                    pixels.copy(atlas.pixels,1+(y+row)*atlas.stride+x*4,row*size*4,(row+1)*size*4)
                }
                if(motion==='attack')tips.push(tip)
            }
        }
        origins.push(tips)
        atlas.save(new URL(type+(variant?'-'+variant:'')+'.png',output))
    }
    return {size, walk, death, attack, display, columns, foot, walkFps, attackFps, origins}
}
meta.types.DARK_KNIGHT=troupe('DARK_KNIGHT',54,82,1000/65,18,knight)
const familles=[
    ['GOBLIN',44,20,20], ['ORC',54,14,15], ['SAPEUR',47,17,17],
    ['TROLL',66,12,14], ['CHARIOT',64,14,15],
]
familles.forEach(([type,display,walkFps,attackFps],index)=>{
    meta.types[type]=troupe(type,display,85,walkFps,attackFps,
        (i,variant,motion)=>troop(index,variant,i,motion))
})
writeFileSync(new URL('../../components/game/bestiary.json',output),JSON.stringify(meta,null,2)+'\n')
