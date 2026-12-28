// Les coordonnées viennent du point d'impact du sprite et de la cible du serveur.
const {sin,cos,PI,round,max,min,hypot}=Math
const white=0xfffee2, gold=0xffcc53, coal=0x291733
type Pixel = (x:number,y:number,color:number,size:number,alpha:number)=>void
export function strike(type:string,variant:number,frame:number,x:number,y:number,tx:number,ty:number,scale:number,left:boolean,draw:Pixel){
    const w=variant%4, dir=left?-1:1
    const stone=type==='TROLL',ice=type==='CHARIOT',machine=type==='SAPEUR',orc=type==='ORC'
    if(frame<2 || frame>=12)return
    const c=ice?[0x67efff,0xb7aeff,0x6abaff,0x71fff3][w]
        :stone?[0xff651f,0xff9831,0xff4626,0xff9d36][w]
        :machine?[0xffaa29,0xff6632,0xffdb63,0xff853c][w]
        :orc?[0xff6837,0xffaf38,0xff5532,0xff4056][w]:[0xccff68,0x95ffe3,0xfeff72,0x7aff92][w]
    const shade=ice?0x3575c9:stone?0xb53429:machine?0xdf4b22:orc?0xb02a41:0x429270
    const length=hypot(tx-x,ty-y)/scale || 1
    const along=(tx-x)/(length*scale),down=(ty-y)/(length*scale)
    const alpha=min(1,(12-frame)*.6)
    function px(u:number,v:number,col:number,r=1,a=1){
        draw(round(tx+u*scale),round(ty+v*scale),col,max(1,round(r*scale)),a*alpha)
    }
    function line(u:number,v:number,U:number,V:number,col:number,r=1,a=1){
        const n=max(1,Math.ceil(hypot(U-u,V-v)*scale/max(1,r*scale*.58)))
        for(let i=0;i<=n;i++)px(u+(U-u)*i/n,v+(V-v)*i/n,col,r,a)
    }
    function ray(z:number,h:number,col:number,r:number,a=1){
        px(z*along-h*down,z*down+h*along,col,r,a)
    }
    function glint(u:number,v:number,r:number){
        line(u-r,v,u+r,v,c,2)
        line(u,v-r*1.35,u,v+r*1.35,c,2)
        line(u-r*.6,v,u+r*.6,v,white)
        line(u,v-r,u,v+r,white);px(u,v,white,4)
    }
    function shards(t:number,n:number,gravity:number){
        for(let i=0;i<n;i++){
            const angle=i*2.399+w*.54,r=(6+t*(18+i%4*6))
            const u=cos(angle)*r,v=sin(angle)*r*.73+gravity*t*t
            const a=1-t*t
            line(u,v,u-cos(angle)*5*(1-t),v-sin(angle)*5*(1-t),i%2?c:shade,2,a)
            px(u,v,i%3?white:c,2,a)
        }
    }
    function arc(t:number,r:number,side:number,h:number){
        for(let j=0;j<=32;j++){
            const k=j/32,b=-1.42+3.1*t-k*1.96
            const u=dir*(r*cos(b)-r*.7),v=side*r*sin(b)+h
            const size=max(1,(1-k)*(orc?9:5))
            px(u,v,shade,size+2,.45)
            px(u,v,c,size);px(u+dir,v,white,max(1,size*.5))
            if(j%4===0)px(u+dir*6,v,c,2)
        }
    }
    const t=max(0,(frame-6)/6)
    if(ice){
        // Trois éclats sur des arcs indépendants, lancés à intervalles décalés.
        const sx=-length*along,sy=-length*down
        const rise=min(32,12+length*.22)
        if(frame<5.5){
            const r=4+(frame-2)*2
            for(let i=0;i<6;i++){
                const a=i*PI/3+frame*.6
                px(sx+r*cos(a),sy+r*sin(a),c,3)
            }
            glint(sx,sy,r*.7)
        }
        for(let i=0;i<3;i++){
            const k=(frame-3-i*.88)/5
            if(k<0 || k>=1)continue
            const lift=rise+(1-i)*11
            const bend=dir*(i-1)*12
            const q=4*k*(1-k)
            const u=sx*(1-k)+bend*q,v=sy*(1-k)-lift*q
            // Orienter les facettes dans la tangente de la trajectoire.
            const a=Math.atan2(-sy-4*lift*(1-2*k),-sx+4*bend*(1-2*k))
            const dx=cos(a),dy=sin(a),r=(i===0?10:7)+(w===2?2:0)
            for(let j=1;j<=6;j++){
                const b=max(0,k-j*.032),s=4*b*(1-b)
                px(sx*(1-b)+bend*s,sy*(1-b)-lift*s,c,5-j*.55,.66-j*.09)
            }
            for(let j=-r;j<=r;j++){
                const h=(1-Math.abs(j)/r)*(w===1?5:3.5)
                const X=u+j*dx,Y=v+j*dy
                px(X,Y,0x16376a,2*h+2)
            }
            for(let j=-r+1;j<r;j++){
                const h=(1-Math.abs(j)/r)*(w===1?4:3)
                const X=u+j*dx,Y=v+j*dy
                px(X,Y,shade,h*2)
                px(X+dy*h*.55,Y-dx*h*.55,c,h*1.35)
            }
            line(u-dx*r*.65,v-dy*r*.65,u+dx*r,v+dy*r,white,1.5)
            if(w===3)glint(u,v,3)
        }
        if(frame>=8){
            const z=(frame-8)/4
            for(let i=0;i<6;i++){
                const a=PI*i/3+.3,r=(7+z*13)*(w===0?1.2:1)
                const u=cos(a)*r,v=sin(a)*r
                line(0,0,u,v,c,3,1-z);line(0,0,u,v,white,1,1-z)
                for(const s of [-1,1])line(u*.55,v*.55,u*.55+cos(a+s*.8)*5,v*.55+sin(a+s*.8)*5,c,2,1-z)
            }
            shards(z,12,8);glint(0,0,9*(1-z))
        }
        return
    }
    if(frame<4.5)return
    if(stone){
        if(frame<6)return
        // Une poussée de terre remplace la précédente avant de jaillir sous la cible.
        const steps=min(5,max(2,round(length/23)))
        for(let i=0;i<=steps;i++){
            const k=i/steps,last=i===steps
            const age=(frame-6-3*k)/(last?3:2.1)
            if(age<0||age>=1)continue
            const u=(k-1)*length*along,v=(k-1)*length*down
            const lift=sin(PI*(.14+.86*age))
            const width=(last?21:13)*(.68+age*.64)
            for(let j=0;j<20;j++){
                const a=j*PI/10
                px(u+cos(a)*width,v+sin(a)*width*.28,coal,4,.72*(1-age))
                px(u+cos(a)*width,v+sin(a)*width*.28-1,c,2,1-age)
            }
            for(let j=-1;j<=1;j++){
                const h=round((last?29:19)*lift*(j===0?1:.6)*(w===1?1.18:1))
                const dx=u+j*(last?10:7),lean=j*.32+dir*(w===3?.38:.12)
                for(let z=0;z<h;z++){
                    const X=dx+lean*z,Y=v-z
                    const r=round((1-z/h)*5)+1
                    // Des tranches horizontales gardent la pointe et les arêtes lisibles.
                    const seam=round(sin(z*.48)*r*.55)
                    for(let dx=-r;dx<=r;dx++){
                        const face=dx<0?0xc57953:0x603042
                        const color=Math.abs(dx)===r?coal:dx===seam?(z%5<2?gold:c):dx===1-r?0xffbe71:face
                        px(X+dx,Y,color)
                    }
                }
                px(dx+lean*h,v-h-1,gold,2)
                px(dx+j*age*10,v-h-3-age*5,coal,4)
                px(dx+j*age*10-1,v-h-4-age*5,c,2)
            }
            if(last){
                shards(age,14,10)
                if(w===2)glint(0,-8,8*(1-age))
            }
        }
        return
    }
    if(frame<9){
        const reach=min(1,(frame-4.5)*.78)
        for(let i=0;i<=length*reach;i+=1.3){
            const h=machine?sin(i*.55+frame*2)*2:sin(PI*i/length)*(orc?-5:3)
            ray(i-length,h,shade,5,.65);ray(i-length,h,c,3);ray(i-length,h,white,1)
        }
    }
    if(machine){
        if(frame<5)return
        if(w===0)for(let i=0;i<3;i++){
            const u=sin(frame*2+i*2.09)
            line(-dir*9,5*u,dir*5,-3*u,gold,2)
        }
        if(w===1||w===2)for(let i=0;i<32;i++){
            const a=i*PI/16+frame*.5,r=w===1?7+t*16:10+2*(i%2)
            px(cos(a)*r*(w===1?.4:1),sin(a)*r,i%2?gold:white,2,1-t)
        }
        if(w===3)for(const s of [-1,1])line(-10,s*9,9,-s*9,white,2,1-t)
    }else if(orc&&w===2){
        if(frame>=6)for(let i=0;i<30;i++)px(cos(i*.21)*(6+t*21),sin(i*.21)*(6+t*21),gold,2,1-t)
    }else if(frame<9){
        arc((frame-4.5)/4,orc?25:18,w===1?-1:1,1)
        if(w===3)arc((frame-4.5)/4,orc?21:15,-1,-3)
        if(w===2)arc((frame-4.5)/4,12,1,5)
    }
    if(frame>=5.6){
        shards(t,orc?14:machine?17:8,machine?17:9)
        if(t<.68)glint(0,0,(orc?14:10)*(1-t))
        if(orc||machine)for(let i=0;i<5;i++){
            const u=cos(i*2.5)*t*28,v=-sin(t*PI)*(9+i*3)+15*t
            px(u,v,coal,5);px(u-1,v-1,0xc48557,3)
        }
    }
}
