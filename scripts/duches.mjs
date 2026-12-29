// Les quatre duchés. Lumière de gauche, ombres froides, tuiles en aplats.
// Depuis la racine du dépôt : node scripts/duches.mjs
import { sheet, brushes } from './pixel.mjs'
import { mkdirSync } from 'node:fs'
const out=new URL('../frontend-web/public/duchies/',import.meta.url)
mkdirSync(out,{recursive:true})
const W=144,H=176,N=12
const {round:R,cos,sin,PI,min,max,abs}=Math
const schemes={
  desert:['422844 71405b a65755 d78659 f2ae65 ffda8a fff3c0','272743 234363 22637b 298797 44b9b1 98e3be fdf7ae','c44c3d'],
  spring:['332648 55426b 7d698b a29797 c6bc98 e8e1ae fffacb','122338 18353e 1b5148 207150 489452 91c260 fffcba','348360'],
  autumn:['33234b 513664 77517a a16e80 cc8d80 f6bc8d ffe6ac','2d1736 581e48 902348 b93640 e85a35 ff8f47 ffd591','b12446'],
  fourche:['1a244d 2d457f 5574b1 84a5d8 b5dcf8 e2faff ffffff','201b49 313571 355999 3788bc 4fb6de 91def4 fcffff','395ca5']
}
const gold='532947 944453 c57441 e49c41 ffcd58 ffe895 fffbcf'.split(' ')
const green='222441 293756 355452 547744 8fae49 c4d661 f6f2a5'.split(' ')
const blossom='44314f 70365d aa5470 d47182 f39393 ffc2a3 ffe6ba'.split(' ')
const ember='3a1c37 812239 c43031 ee4724 ff9226 ffdd58 fff5a9'.split(' ')
const clear='00000000'
for(const [id,palette] of Object.entries(schemes)){
 const winter=id==='fourche',desert=id==='desert',spring=id==='spring',fall=id==='autumn'
 const wall=palette[0].split(' '),roof=palette[1].split(' '),ink=wall[0]
 const atlas=sheet(W*N,H*5),target={atlas,offset:1}
 const raw=brushes(W,H,target)
 // Au printemps, la herse fait face au pont central. Les trois autres
 // duchés gardent la façade oblique et le flanc droit des tourelles.
 let ox=0,oy=0,slope=0
 function plane(x,y,k=0){
    if(spring)return
    ox=x;oy=y;slope=k
 }
 const X=x=>R(x)+ox,Y=(x,y)=>R(y)+oy+R((R(x)-72)*slope)
 function px(x,y,c){raw.px(X(x),Y(x,y),c)}
 function box(x,y,w,h,c){
    for(let i=0;i<w;i++)raw.box(X(x+i),Y(x+i,y),1,h,c)
 }
 function line(x,y,a,b,c){raw.line(X(x),Y(x,y),X(a),Y(a,b),c)}
 function oval(x,y,w,h,c){raw.oval(X(x),Y(x,y),w,h,c)}
 function diamond(x,y,w,h,c){raw.diamond(X(x),Y(x,y),w,h,c)}
 function flank(x,y,h,d){
    for(let i=0;i<=d;i++){
       const u=x+i,b=y-R(.55*i),v=b-h
       raw.box(u,v,1,h+1,ink)
       if(i===d||!i)continue
       raw.box(u,v+2,1,h-3,wall[2])
       for(let j=1;j<h;j++){
          if(j%6===0||(i+4*Math.floor(j/6))%9===0)raw.px(u,b-j,wall[1])
          else if(j%6===5)raw.px(u,b-j,wall[3])
       }
       raw.box(u,v,1,2,wall[4]);raw.box(u,b-4,1,2,wall[1])
       if(i%9<5){
          raw.box(u,v-5,1,5,wall[i%9===0?1:3])
          raw.px(u,v-5,wall[5])
       }
       if(i%10===5){raw.box(u,v+8,2,9,ink);raw.box(u,v+10,1,4,gold[3])}
    }
 }
 const hash=(i,j=0)=>((i*73+j*41+i*j*17+138523)%103+103)%103
 for(let stage=0;stage<5;stage++)for(let frame=0;frame<N;frame++){
    plane(0,0)
    target.offset=1+frame*W*4+stage*H*atlas.stride
    const t=2*PI*frame/N
    const night=stage>=3
    function trim(x,y,w,p=wall){
        box(x-1,y,w+2,5,ink)
        for(let i=0;i<w;i++){
            const k=i<w*.4?1:i<w*.58?3:i<w*.93?4:2
            px(x+i,y,p[k+1]);px(x+i,y+1,p[k]);px(x+i,y+2,p[max(1,k-1)])
        }
        line(x+R(w*.56),y,x+w-3,y,p[6])
    }
    function masonry(x,y,w,h,round=true){
        box(x-1,y-1,w+2,h+2,ink)
        for(let i=0;i<w;i++){
            const a=1-i/w,k=round?(a<.09?1:a<.34?2:a<.47?3:a<.61?4:a<.88?5:a<.96?4:3):(a<.35?2:a<.42?3:a<.97?5:3)
            box(x+i,y,1,h,wall[k]);if(a>=.61&&a<.69)box(x+i,y,1,h,wall[6])
            for(let j=1;j<h-1;j++){
                const v=hash(x+i,y+j)
                if(v<4&&j%4===0)box(x+i,y+j,min(w-i,2+v),1,wall[k-1])
                if(v===10&&j%3===0)px(x+i,y+j,wall[min(k+1,6)])
            }
        }
        box(x,y,w,2,wall[1]);box(x,y+2,w,2,wall[2])
        for(let j=7;j<h;j+=8)for(let i=1;i<w-3;i+=7)if(hash(x+i,y+j)<28)box(x+i,y+j,3,1,wall[i<w*.41?1:4])
    }
    function arch(x,y,r,h,lit=true){
        for(let j=-r-2;j<=r+2;j++){
            const a=abs(j),z=R((desert||fall?a:a*a/(r+2))*.84)
            box(x+j,y+z,1,h-z+1,wall[j<0?2:6])
            if(a<=r+1)box(x+j,y+1+z,1,h-z,wall[1])
            if(a<=r)box(x+j,y+2+z,1,h-z-1,ink)
        }
        if(lit){
            const glow=sin(t+x*5)>.15
            box(x-r+1,y+4,2*r-1,h-4,night?wall[1]:glow?gold[4]:gold[3])
            if(!night)box(x,y+3,1,h-5,gold[6])
            if(r>2){box(x,y+4,1,h-4,wall[2]);box(x-r,y+6,2*r+1,1,wall[2])}
        }
        line(x-r-2,y+h+1,x+r+2,y+h+1,wall[2])
        line(x,y+h+1,x+r+2,y+h+1,wall[6])
    }
    function flag(x,y,size=18){
        box(x-1,y-size-3,2,size+6,wall[1]);box(x,y-size-3,1,size+5,gold[4])
        diamond(x,y-size-2,2,3,gold)
        const n=stage>=3?9:stage===2?14:19
        for(let j=1;j<=n;j++){
            const u=x-j,v=y-size+R(1.7*sin(t-.31*j+x)+j*.16),a=2+R(2*sin(t-.31*j+x))
            const h=10-R(j*.26)-(j>n-5?2:0)
            box(u,v,1,h+1,ink);box(u,v+1,1,h-1,desert?ember[a+1]:roof[a+1])
            px(u,v,gold[4]);if(j<n-4)px(u,v+h-1,gold[3])
            if(j>=4&&j<=8)box(u,v+4-(2-abs(j-6)),1,5-2*abs(j-6),gold[5])
        }
    }
    // Palais des érables. La ligne des tuiles se relève aux angles,
    // les arêtiers rejoignent la faîtière au-dessus des galeries.
    const slate=['1b1730','302043','483051','66445e','895969','bb8176','edbc96']
    function eaves(x,y,r,h){
        for(let i=-r;i<=r;i++){
            const u=x+i,a=abs(i)/r
            const lift=R(6*a**5)
            const rise=R(h*(1-max(0,(a-.26)/.74))**2)
            const top=y-5-lift-rise,edge=y-lift
            box(u,top,1,edge-top+5,ink)
            for(let v=top+1;v<edge;v++){
                const rib=R(i*(.76+(edge-v)*.026))%4===0
                const shade=(i<0?2:1)+(rib?1:0)+(v===top+1?1:0)+((edge-v)%4===1&&i<0?1:0)
                px(u,v,slate[shade])
            }
            px(u,top,slate[5]);px(u,edge-1,slate[4])
            px(u,edge,gold[i%4===0?5:3]);px(u,edge+2,roof[3])
            if(abs(i)<r-4&&i%5===0){
                box(u-1,edge+3,3,2,roof[1]);box(u,edge+3,1,3,gold[3])
            }
        }
        const ridge=R(r*.26)
        line(x-ridge,y-h-5,x+ridge,y-h-5,gold[4])
        for(const s of [-1,1]){
            for(let j=0;j<=12;j++){
                const a=j/12,u=x+s*R(ridge+(r-ridge)*a),v=y-5-R(h*(1-a)**2+6*a**5)
                px(u,v,gold[3]);px(u,v+1,slate[5])
            }
            line(x+s*(r-5),y-6,x+s*r,y-12,gold[4])
            line(x+s*r,y-12,x+s*r,y-14,ink)
            px(x+s*r,y-14,gold[5])
        }
    }
    function lantern(x,y){
        const u=x+R(sin(t+x)*.8)
        line(x,y,u,y+5,gold[2])
        oval(u,y+7,3,4,ink);oval(u,y+7,2,3,roof[3])
        box(u-1,y+5,2,5,ember[sin(t+x)>.1?5:4])
        box(u-2,y+3,5,1,gold[3]);box(u-1,y+11,3,1,gold[4])
        box(u,y+12,1,3,roof[3])
    }
    function pavilion(x,y,r,h,depth=21){
        const w=r-6
        box(x-w,y,2*w+1,depth,ink)
        for(let i=-w+2;i<w;i++){
            const u=x+i,k=(i+w)%7
            box(u,y+4,1,depth-7,roof[i>w*.52?1:2])
            if(k===0)box(u,y+4,1,depth-6,roof[4])
            if(k>1&&k!==4&&k<7){
                box(u,y+6,1,depth-11,night?wall[1]:gold[i>w*.52?2:sin(t+i*.12)>.4?5:4])
                px(u,y+9,roof[1])
            }
        }
        box(x-w-2,y+depth-4,2*w+5,4,ink)
        box(x-w-2,y+depth-4,2*w+5,1,gold[3])
        box(x-w,y+depth-3,2*w+1,1,roof[3])
        eaves(x,y,r,h)
    }
    function palace(){
        masonry(41,95,64,43,false)
        for(const s of [-1,1]){
            const u=70+31*s
            masonry(u-10,81,20,46,false)
            pavilion(u,71,16,10)
            pavilion(u,89,20,6)
        }
        pavilion(71,43,22,12)
        flag(71,27,13)
        pavilion(71,62,28,8)
        pavilion(71,81,35,9)
        pavilion(71,101,41,9,24)
        for(const s of [-1,1]){
            lantern(71+s*18,44)
            lantern(71+s*24,63)
            lantern(71+s*31,82)
            lantern(71+s*36,101)
        }
    }
    function cap(x,y,r,h,kind,main=false){
        const dome=kind==='dome',steep=kind==='steep',leaf=kind==='leaf'
        for(let j=0;j<=h;j++){
            const a=j/h
            const m=R(r*(dome?Math.sqrt(max(0,1-(a-1)**2))*(1-.09*a):leaf?.12*a+.88*a**1.65:steep?a**1.18:a))
            for(let i=-m;i<=m;i++){
                const b=-i/(m||1)
                let k=b<-.76?1:b<-.18?2:b<.16?3:b<.88?4:3
                if(b>.18&&b<.36)k=5
                if(!dome&&j%5===0&&abs(i)>1)k--
                if(abs(i)===m)k=i<0?4:0
                if(dome&&abs(b-.63)<.055)k=5
                if(winter&&b>.3 && (j%10<3||j>h-6))k=6
                px(x+i,y-h+j,roof[k])
            }
        }
        if(main||dome){
            for(const q of [-1,1])for(let j=4;j<h;j++){
                const a=j/h
                const m=R(r*(dome?Math.sqrt(1-(1-a)**2)*.78:(leaf?a**1.65:a)*.88))
                px(x+q*m,y-h+j,q<0?roof[2]:gold[4])
            }
        }
        trim(x-r,y,2*r+1,desert?gold:roof)
        if(winter){box(x-r,y,2*r,2,wall[6]);for(let i=-r+2;i<r;i+=5)box(x+i,y,1,2+hash(x+i,y)%6,wall[5])}
        if(leaf)for(const s of [-1,1]){
            line(x+s*(r-5),y,x+s*(r+3),y-5,roof[1]);line(x+s*(r-3),y,x+s*(r+3),y-4,gold[4])
        }
        box(x-1,y-h-5,2,7,gold[2]);box(x,y-h-5,1,6,gold[5])
        diamond(x,y-h-4,2,3,gold)
        if(main)flag(x,y-h-2,13)
    }
    function crenels(x,y,w){
        trim(x,y,w)
        for(let j=0;j<w-2;j+=7){
            const u=x+j
            box(u-1,y-6,7,6,ink);box(u,y-5,5,6,wall[j<w*.38?2:4]);box(u+2,y-5,3,5,wall[j<w*.38?3:5])
            box(u,y-6,5,1,wall[6]);px(u+4,y-5,wall[6])
        }
    }
    function tower(x,base,r,y,h,kind,main=false){
        masonry(x-r,y+1,r*2+1,base-y)
        trim(x-r-1,base-4,2*r+3)
        for(let Y=y+8;Y<base-12;Y+=22){
            if(Y>y+8)trim(x-r-1,Y-5,2*r+3)
            if(r>10){arch(x-5,Y,2,10);arch(x+5,Y-1,2,10)}
            else arch(x+1,Y,1,9)
        }
        if(kind==='battlement'){crenels(x-r-2,y,2*r+5);return}
        trim(x-r-2,y+2,2*r+5)
        for(let j=-r;j<r;j+=5){box(x+j,y+5,3,3,wall[j<0?1:3]);box(x+j+1,y+4,2,3,wall[j<0?3:5])}
        cap(x,y,r+3,h,kind,main)
    }
    function gable(x,y,r,h,depth=2){
        // Le versant suit la fuite du mur droit. Les rangs d'ardoises
        // restent parallèles au faîtage, même sur la porte avancée.
        const u=X(x),v=Y(x,y-h-5),width=r+4,rise=Y(x+width,y-3)-v
        for(let d=depth;d>=0;d--){
            const lift=R(d*.55)
            for(let j=0;j<=width;j++){
                const row=Math.floor(j/5)
                const snow=j<3+hash(d>>2,x)%4 || j>width-3-hash(d>>1,y)%3
                const joint=(d+row*3)%7===0
                const shade=snow?(j<3?6:5):j%5===4?1:joint?2:j%5===0?4:3
                raw.box(u+d+j,v+R(j*rise/width)-lift,1,3,d===depth?ink:roof[shade])
            }
        }
        const lift=R(depth*.55)
        raw.line(u,v,u+depth,v-lift,gold[4])
        for(let i=0;i<3;i++)raw.line(u+width,v+rise+i,u+width+depth,v+rise-lift+i,[roof[6],roof[2],ink][i])

        for(let i=-r;i<=r;i++){
            const j=R(abs(i)*h/r)
            box(x+i,y-h+j,1,h-j+2,wall[i<0?2:4])
            box(x+i,y-h+j-5,1,7,roof[i<0?1:3])
            box(x+i,y-h+j-5,1,3,wall[6])
        }
        for(const s of [-1,1]){line(x,y-h-2,x+s*(r+4),y,roof[2]);line(x,y-h-3,x+s*(r+4),y-3,gold[4])}
        diamond(x,y-h+5,3,5,gold)
    }
    function foliage(x,y,r,p){
        for(let i=0;i<17;i++){
            const h=hash(i,x+y),u=x+R(r*cos(i*2.39)*h/108),v=y+R(r*.8*sin(i*2.39)*h/105)
            const a=R(r*.44)
            oval(u,v,a+1,a,ink);oval(u,v-1,a,a-1,p[2]);oval(u+1,v-2,a-1,max(1,a-2),p[3])
            box(u,v-a,3,2,p[4]);px(u+2,v-a,p[5])
            if(winter)line(u-2,v-a,u+2,v-a,wall[6])
        }
    }
    function banner(x,y,h){
        const cloth=desert?ember:roof
        for(let j=-5;j<=5;j++){
            const len=h-abs(j)+R(sin(t+x)*.8)
            box(x+j,y,1,len,abs(j)===5?gold[3]:cloth[j<0?2:3]);px(x+j,y+len,gold[5])
        }
        box(x-7,y-1,15,2,gold[2]);box(x-7,y-1,15,1,gold[5]);diamond(x,y+7,3,4,gold)
    }
    function rubble(x,y,r){
        for(let j=0;j<20;j++){
            const u=x+hash(j,x)%(2*r)-r,v=y-hash(x,j)%6,w=3+j%4
            box(u,v,w,4,ink);box(u+1,v,w-2,3,wall[1+j%3]);box(u,v,w-1,1,wall[4])
        }
    }
    function breach(x,y,r,h){
        for(let j=-r;j<=r;j++){
            const v=y+R((r-abs(j))*.54)+2*R(sin(j*.82))
            box(x+j,v,1,h-v+1,wall[1])
            box(x+j,v,1,2,wall[4]);if(j%3===0)px(x+j,v+2,wall[3])
        }
        for(let i=-r+3;i<r;i+=5)box(x+i,y+7+hash(x,i)%5,2,6,ink)
    }
    function fissure(x,y,dir){
        for(let j=0;j<6;j++){
            const X=x+dir*(j%2?4:-2),Y=y+3
            line(x+1,y,X+1,Y,wall[4]);line(x,y,X,Y,ink)
            if(j===2)line(X,Y,X+6*dir,Y+3,ink)
            x=X;y=Y
        }
    }
    function flame(x,y,r){
        for(let i=0;i<5;i++){
            const a=(i/5+frame/N)%1
            const u=x+R(3*sin(i*2+a*3)-a*12),v=y-r-R(a*29)
            oval(u,v,R(3+a*5),R(3+a*3),a>.8?'45334b44':'352b42ab')
            px(u+5,v+1,ember[4])
        }
        for(let i=-r;i<=r;i++){
            const h=R((r-abs(i))*(2+.66*cos(t*2+i*.55))+.9)
            for(let j=0;j<h;j++){
                const k=R(2*sin(t*2+j*.4)*j/h)
                px(x+i+k,y-j,ember[min(5,2+R(3*(1-j/h)))])
            }
        }
    }
    // Le beffroi reste dans l'axe du pont, encadré par deux petits clochetons.
    function belfry(){
        for(const x of [44,100])tower(x,134,8,83,27,'steep')
        masonry(59,56,27,64,false)
        for(const x of [59,83]){
            box(x,55,3,51,wall[2]);box(x,55,1,51,wall[6])
            diamond(x+1,54,3,11,roof)
        }
        cap(72,54,14,32,'steep',true)
        for(const x of [66,72,78])arch(x,60,1,10)
        trim(58,72,29,gold)
        oval(72,82,8,8,ink);oval(72,82,7,7,gold[3]);oval(72,82,6,6,roof[1])
        for(let i=0;i<12;i++)px(72+5*cos(PI*i/6),82+5*sin(PI*i/6),gold[5])
        line(72,82,69,79,wall[6]);line(72,82,75,80,wall[6])
        masonry(36,101,73,28,false)
        for(let i=-38;i<=38;i++){
            const h=R(5+10*min(1,(38-abs(i))/11))
            box(72+i,102-h,1,h,roof[i%5===0?2:i<0?4:3])
            px(72+i,102-h,roof[5])
            for(let j=4;j<h;j+=4)px(72+i,102-j,roof[i<0?3:2])
        }
        trim(34,101,77,roof)
        for(const x of [51,93]){diamond(x,95,5,6,gold);diamond(x,95,4,5,roof)}
        for(let i=0;i<7;i++)arch(42+i*10,107,2,11)
        for(const x of [44,100]){
            foliage(x,110,8,green);foliage(x,109,6,blossom)
        }
    }
    function oasis(){
        for(const x of [37,105]){
            tower(x,139,6,61,11,'dome')
            for(const y of [65,82]){
                trim(x-9,y,19,gold)
                box(x-6,y+5,2,10,roof[2]);box(x+5,y+5,2,10,roof[3])
            }
        }
        masonry(46,66,51,70)
        cap(71,65,29,33,'dome',true)
        for(let i=-2;i<=2;i++){
            const u=71+i*9
            arch(u,74,2,12)
            diamond(u,68,2,3,gold)
        }
        trim(44,88,55,gold)
        for(let i=0;i<25;i++)diamond(47+i*2,94,1,2,i%2?roof:gold)
        for(let i=0;i<3;i++)arch(56+i*15,99,5,21)
        for(const x of [43,99]){
            tower(x,133,10,100,15,'dome')
            banner(x,107,16)
        }
    }
    // Les aiguilles de glace alternent facettes blanches et reflets du ciel.
    function crystal(x,y,r,h){
        for(let j=0;j<=h;j++){
            const w=R(r*(j/h)**1.35)
            for(let i=-w;i<=w;i++){
                const k=i===0?5:i<0?(i<-w*.68?6:4):i>w*.75?1:2
                px(x+i,y-h+j,roof[k])
            }
            if(j>h*.55&&j%9===1)line(x-w+1,y-h+j,x,y-h+j+1,wall[6])
        }
        trim(x-r,y,2*r+1,roof)
        for(let i=-r+1;i<r;i+=4)box(x+i,y+2,1,3+hash(i,x)%6,roof[5])
        if(sin(t+x)>.55){
            line(x-2,y-h+4,x+2,y-h+4,wall[6])
            line(x,y-h+1,x,y-h+7,wall[6])
        }
    }
    function icePalace(){
        for(const s of [-1,1]){
            const u=73+s*26
            tower(u,132,9,83,24,'steep')
            crystal(u,83,12,39)
            masonry(u-s*12-4,61,9,46)
            crystal(u-s*12,60,6,31)
        }
        masonry(62,50,23,68)
        crystal(73,50,13,44)
        for(const x of [67,73,79])arch(x,58,1,18)
        for(const x of [62,84])diamond(x,61,3,17,roof)
        masonry(41,99,65,37,false)
        cap(73,99,35,23,'cone')
        gable(73,101,25,28,21)
        for(const x of [51,95])banner(x,104,17)
        arch(73,88,4,14)
    }
    // Relief en trois plans : citadelle, basse-cour et porte avancée.
    oval(72,153,70,14,'23152961');oval(71,155,64,10,'23152991')
    plane(7,-2,.12)
    const kind=desert?'dome':spring?'leaf':fall?'steep':'cone'
    if(stage<4){
        masonry(22,108,100,42,false)
        if(desert)oasis()
        else if(spring)belfry()
        else if(fall)palace()
        else icePalace()
        // Le pan droit s'effondre le premier. Les tourelles restantes changent la silhouette.
        if(stage>=2){
            for(let x=85;x<135;x++)box(x,-12,1,89+R(16*sin(x*.11))+hash(x,4)%6,clear)
            rubble(96,97,10)
        }
        if(stage>=3){
            for(let x=17;x<116;x++)box(x,-12,1,77+R(9*sin(x*.19))+hash(x,2)%8,clear)
            rubble(68,78,11);fissure(71,78,-1)
        }
        for(const s of [-1,1]){
            plane(s<0?2:6,s<0?-6:-9)
            const x=(spring?72:71)+s*47
            if(stage>=2&&s>0||stage>=3){
                masonry(x-10,113,21,38);breach(x,110,11,127)
            }else{
                const top=desert?90:spring?88:fall?91:101
                if(fall){
                    masonry(x-10,96,21,54,false)
                    pavilion(x,91,17,10)
                    pavilion(x,109,18,6)
                }else tower(x,150,10,top,desert?15:23,kind)
                if(spring&&s<0)flag(x,top-27,13)
                if(winter){crystal(x,top,13,32);gable(x,113,12,11)}
            }
        }
    }else{
        for(let i=0;i<7;i++){
            const x=22+16*i,h=28+hash(i,8)%25
            masonry(x-8,153-h,16,h)
            breach(x,149-h,8,167-h)
        }
        rubble(55,124,18);rubble(97,130,17)
    }
    if(!spring){
        flank(92,162,41,38)
        plane(4,-11)
        if(stage<2){
            if(fall){
                masonry(109,115,21,38,false)
                eaves(119,112,17,6)
            }else tower(119,153,11,113,desert?14:20,kind)
            banner(119,120,18)
        }else rubble(119,152,10)
    }
    plane(-17,-2,.19)
    const start=spring?16:31, span=spring?112:78
    masonry(start,129,span,25,false)
    crenels(start-1,127,span+2)
    for(const x of spring?[22,36,47,97,108,122]:[34,46,94,105]){
        arch(x,135,2,10,false)
        box(x+3,141,3,11,wall[3])
    }
    for(const x of spring?[36,108]:[35,107]){
        plane(-17,-2+R((x-72)*.19),.04)
        if(stage>=3&&x>70||stage===4){rubble(x,152,12);continue}
        if(fall){
            masonry(x-10,121,21,36,false)
            eaves(x,121,16,9)
        }else tower(x,157,10,121,desert?12:winter?16:19,kind)
        if(winter)crystal(x,121,13,25)
        banner(x,127,19)
    }
    // Herse, voussoirs et écusson propre à la maison.
    if(!spring)flank(72,162,42,12)
    plane(-18,-1,.19)
    masonry(spring?54:53,118,37,42,false)
    if(stage<4){
        if(winter)gable(71,121,21,18,16)
        else if(spring)cap(72,115,22,12,'leaf')
        else if(fall)eaves(72,116,27,9)
        else if(desert)cap(72,115,22,12,'dome')
        else crenels(51,116,41)
        if(desert)trim(51,118,41,roof)
        arch(72,128,10,32,false)
        for(let i=-8;i<=8;i+=3)box(72+i,131+abs(i),1,16-abs(i),wall[2])
        box(64,142,17,2,wall[1])
        for(let i=-6;i<=6;i++)box(72+i,148+abs(i),1,12-abs(i),wall[1])
        if(desert){
            for(const q of [-1,1]){
                const x=72+q*13
                box(x-1,135,3,24,gold[2]);box(x,135,1,24,gold[5])
                line(x,134,72,125,roof[2]);line(x,132,72,123,gold[5])
                trim(x-2,133,5,roof)
            }
        }else if(spring){
            for(const q of [-1,1])for(let i=0;i<5;i++){
                const x=72+q*(i*3+2),y=125+R(i*i*.6)
                foliage(x,y,3,i%3?green:blossom)
            }
        }else if(fall){
            for(const x of [56,88]){
                box(x-2,119,5,41,ink);box(x-1,120,3,38,roof[2])
                box(x-1,121,1,37,roof[4]);box(x-2,155,5,2,gold[3])
                lantern(x,117)
            }
            box(59,128,27,32,ink)
            for(let i=0;i<8;i++){
                const u=60+3*i
                box(u,129,2,30,roof[1]);box(u,130,1,29,wall[2])
                if(i===3||i===4)box(u,129,2,30,ink)
                for(let j=0;j<3;j++)px(u,133+j*5,gold[3])
            }
            for(const x of [65,79]){
                box(x-5,137,11,2,roof[0]);diamond(x,142,3,4,gold)
                box(x-4,153,9,2,roof[0])
            }
            box(60,148,25,1,gold[2]);box(58,126,29,2,roof[3])
        }else{
            for(let i=0;i<4;i++){
                const y=138+6*i
                box(58,y,28,2,roof[0]);box(58,y,28,1,roof[4])
                px(63,y,gold[5]);px(79,y,gold[5])
            }
        }
        diamond(72,122,7,8,gold);diamond(72,122,5,6,roof)
        if(desert)oval(72,122,2,2,gold[5])
        if(spring)diamond(72,122,2,4,green)
        if(winter){box(69,122,7,1,wall[6]);box(72,119,1,7,wall[6])}
        if(fall){
            for(const s of [-1,1])line(72,124,72+s*3,121,gold[4])
            line(72,119,72,126,gold[5])
        }
        for(const x of [57,86]){
            box(x-1,138,3,7,ink);diamond(x,137,3,4,gold)
            oval(x,135+R(sin(t+x)),1,2,ember[5])
        }
    }else{breach(71,117,19,145);rubble(70,150,20)}
    for(let i=0;i<4;i++){
        const x=60-i*(spring?2:4)
        box(x,160+i*3,25+4*i,3,wall[2])
        box(x,160+i*3,25+4*i,1,wall[5])
    }
    for(const s of [-1,1]){
        plane(0,s<0?-7:-9)
        const x=(spring?72:71)+s*54
        if(desert){
            const u=x+s*3
            line(x,157,u,132,ink);line(x+1,157,u+1,132,gold[2])
            for(let i=-2;i<=2;i++)for(let j=0;j<10;j++){
                const v=u+R(i*j*.56),Y=132+R((j*j*.1-j)*2-3+abs(i))
                box(v,Y,3,4,green[1]);box(v,Y,2,2,green[4])
            }
        }else{
            foliage(x,146,spring?12:10,fall?ember:green)
            foliage(x+5,151,7,fall?gold:spring?blossom:green)
        }
        for(let j=0;j<(!spring&&s<0?2:4);j++)foliage(x-s*j*8,155+j%2*4+(!spring&&s>0?j*4:0),5+j%3,fall?ember:green)
        if(spring)for(let j=0;j<7;j++){
            const X=x-s*8+R(3*cos(j)),Y=108+j*5
            foliage(X,Y,4,j%3===0?blossom:green)
        }
    }
    if(stage>=1){
        plane(-17,-2,.19)
        fissure(81,127,1);fissure(34,122,-1);fissure(100,136,1)
        rubble(44,160,9);rubble(99,160,7)
        plane(7,-2,.12)
        if(stage<3)fissure(50,91,1)
    }
    if(stage>=2){
        plane(5,-9)
        breach(115,124,12,146);rubble(115,151,12)
        flame(114,121,6);plane(-18,-1,.19);fissure(62,119,-1)
    }
    if(stage>=3){
        plane(-16,-9)
        breach(37,130,12,148);flame(38,134,8)
        plane(3,-2)
        flame(81,stage===4?132:92,9);rubble(86,162,14)
        if(stage===4){plane(-18,-1);flame(64,156,6);rubble(68,163,20)}
    }
    plane(0,0)
    if(stage===0)for(let i=0;i<6;i++){
        const a=(i/6+frame/N)%1,X=14+i*21+R(5*sin(i+t)),Y=R(68+65*a)
        if(a>.12&&a<.87){
            box(X,Y,2,2,spring?blossom[5]:winter?wall[6]:gold[5])
            if(winter||desert)line(X-1,Y+1,X+2,Y+1,wall[6])
        }
    }
 }
 atlas.save(new URL(id+'.png',out))
}
