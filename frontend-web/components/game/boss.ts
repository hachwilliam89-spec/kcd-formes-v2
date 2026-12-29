const maps = ['spring','desert','autumn','fourche']
export function bossVariant(mapId = 'autumn') {
    const index = maps.indexOf(mapId)
    return index < 0 ? 2 : index
}
export const bossColors = [0xc2ec5a,0xffac20,0xff3839,0x68eaff]
export const bossShades = [0x396328,0xc13415,0x861431,0x3945ae]
const {sin,cos,min,max,PI,hypot}=Math

// La cible reste celle du serveur. L'effet accompagne la pose, même si
// le dernier impact a déjà détruit la tour.
export function bossStrike(v:number,pose:number,x:number,y:number,tx:number,ty:number,
    paint:(x:number,y:number,color:number,size:number,alpha:number)=>void, jawAngle?:number){
    const c=bossColors[v],shade=bossShades[v],white=0xfffee2
    const t=min(1,max(0,(pose-5)/4)),fade=v===1 ? min(1,max(0,9-pose)) : min(1,(12-pose)/3)
    const dx=tx-x,dy=ty-y,length=hypot(dx,dy)||1
    const line=(u:number,w:number,a:number,b:number,color:number,r:number,alpha=1)=>{
        const n=Math.ceil(hypot(a-u,b-w)/2)||1
        for(let i=0;i<=n;i++)paint(u+(a-u)*i/n,w+(b-w)*i/n,color,r,alpha*fade)
    }
    const star=(u:number,w:number,r:number)=>{
        line(u-r,w,u+r,w,c,2)
        line(u,w-r*1.5,u,w+r*1.5,c,2)
        paint(u,w,white,3,fade)
    }
    if(v===3){
        // Flocon de visée puis chute verticale de la lance.
        for(let i=0;i<6;i++){
            const angle=i*PI/3+pose*.14
            line(tx,ty-13,tx+cos(angle)*10,ty-13+sin(angle)*10,c,2)
        }
        if(pose<5){star(x,y,pose+2);return}
        const tip=ty+5-96*max(0,1-t*3)
        for(let i=0;i<50;i+=2){
            const r=min(i*.36,(50-i)*.51)+1
            paint(tx,tip-i,shade,r*2+2,fade)
            paint(tx-1,tip-i,c,r*1.65,fade)
            paint(tx-r*.5,tip-i,white,r*.7,fade)
        }
        if(t<.3)return
        for(let i=-3;i<=3;i++){
            const h=(33-5*Math.abs(i))*t
            line(tx,ty+7,tx+i*9,ty-h,shade,7)
            line(tx,ty+6,tx+i*9,ty-h,c,4)
            line(tx-1,ty+4,tx+i*9-1,ty-h,white,1)
        }
    }else if(pose<5){
        if(pose>1)star(x,y,pose+1)
        return
    }else if(v===0){
        // Les racines sortent du poing et s'enroulent autour du socle.
        for(let i=0;i<=40*min(1,t*3+.1);i++){
            const k=i/40,u=x+k*dx,w=y+k*(dy+12)+sin(i*.46)*3
            paint(u,w,0x402337,8,fade)
            paint(u,w-2,shade,6,fade)
            paint(u,w-4,c,2,fade)
            if(i%6===2)line(u,w,u+6,w-10,c,2)
        }
        for(let i=0;i<45*t;i++){
            const u=tx+sin(i*.35)*16,w=ty+12-i
            paint(u,w,shade,6,fade);paint(u,w-2,c,3,fade)
            if(i%4===0)paint(u+4,w-2,0xff96c2,5,fade)
        }
    }else if(v===1){
        // Le premier segment sort dans l'axe du museau, puis rejoint la
        // cible. Les langues extérieures se détachent en petites braises.
        const angle=jawAngle ?? Math.atan2(dy,dx)
        const reach=min(1,t*3+.12)
        const colors=[shade,0xf46015,c,white]
        for(let layer=0;layer<4;layer++){
            for(let i=0;i<=48*reach;i++){
                const k=i/48, wave=sin(k*14-pose*4)
                const bend=k*(1-k)*min(56,length)
                const drift=k*(2.5*wave+sin(25*k-pose*6))
                const u=x+dx*k+(cos(angle)-dx/length)*bend-dy*drift/length
                const w=y+dy*k+(sin(angle)-dy/length)*bend+dx*drift/length
                const r=(4+k*min(17,length*.32))*(1-layer*.25)
                paint(u,w,colors[layer],max(1,r*(1+.23*wave)),fade*.94)
                if(layer===1 && i%4===0){
                    const d=(i%8 ? 1 : -1)*r*(.8+.35*wave)
                    paint(u-dy*d/length,w+dx*d/length,0xff9421,2+2*k,fade*.9)
                }
            }
        }
    }else{
        // La lame projette un croissant de feuilles dans l'axe du coup.
        const k=min(1,.12+t*2)
        for(let i=-22;i<=22;i++){
            const a=i/18,u=x+dx*k+((cos(a)-1)*dx-sin(a)*dy)*31/length
            const w=y+dy*k+((cos(a)-1)*dy+sin(a)*dx)*31/length
            const r=1+9*cos(a)
            paint(u,w,shade,r*1.6,fade)
            paint(u,w,c,r,fade)
            paint(u+dx*3/length,w+dy*3/length,white,r*.45,fade)
        }
    }
    if(t<.32)return
    star(tx,ty,10*(1-t)+2)
    for(let i=0;i<16;i++){
        const a=i*2.4,r=t*(18+i%4*6)
        paint(tx+r*cos(a),ty+r*sin(a)-sin(t*PI)*9,i%2?c:white,2+i%3,fade)
    }
}
