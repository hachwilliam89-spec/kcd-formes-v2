// War Seasons – atelier des troupes. 96 px par pose. Repère des pieds (44,85).
const {round:R,cos:C,sin:S,PI,max,min,abs,ceil}=Math, tau=2*PI
const palettes={
 s:'141024 251e36 393550 535372 8485a0 c6c5d5 fffbe5',
 g:'251321 4b2430 864131 c77239 f4ac51 ffe198 fffde0',
 r:'290f25 57142a 982239 de3435 ff6441 ffaf51 fff3af',
 b:'1d1125 3c2031 643237 925043 c67b51 f3bb78 ffe4ad',
 v:'191728 353143 516532 83a337 b1d64f e6fa83 ffffd9',
 j:'14152a 19303c 23524c 398465 75b768 b3db7d f4ffb5',
 d:'181326 332432 553744 795357 a87666 d99e79 ffe2a3',
 f:'361127 891831 d92c26 ff5820 ff9b24 ffe761 ffffe6',
 a:'0e1329 142642 224869 327ba0 53c7d7 a0eced eeffff',
 i:'161735 292653 3a5481 648eb3 98cada d3f3ef ffffff',
 m:'1e1430 33233c 58324d 8f4a61 cf7981 f1b495 fff9da',
}
const lut={o:0xff21101a}
for(const [k,v] of Object.entries(palettes))v.split(' ').forEach((col,i)=>lut[k+i]=parseInt('ff'+col.match(/../g).reverse().join(''),16))
lut.o=lut.s0
export function troop(family,variant,index,motion='walk'){
 const attack=motion==='attack',death=motion==='die',alt=variant>=4,w=variant%4
 const t=tau*(motion==='walk'?index/24:index/12),phase=t/2
 const hit=attack?[0,-.17,-.37,-.43,-.23,.56,1,.95,.71,.42,.18,.04][index]:0
 const stride=attack||death?0:-S(t),bounce=R((attack||death?0:C(2*t))*1.6+hit*2)
 const buf=Buffer.alloc(96*96*4),u32=new Uint32Array(buf.buffer,buf.byteOffset,9216)
 let tip=[0,0],clipped=0
 function dot(color,x,y){
    x=R(x);y=R(y)
    if(x<0||y<0||x>=96||y>=96){clipped++;return}
    const val=lut[color]
    if(!val)throw Error('couleur '+color)
    u32[x+96*y]=val
 }
 function local(x=0,y=0,angle=0,scale=1){
    const co=C(angle)*scale,si=S(angle)*scale
    const pt=(a,b)=>[R(x+a*co-b*si),R(y+a*si+b*co)]
    function line(c,...q){
       for(let i=2;i<q.length;i+=2){
          const [a,b]=pt(q[i-2],q[i-1]),[h,k]=pt(q[i],q[i+1]),n=max(1,abs(h-a),abs(k-b))
          for(let j=0;j<=n;j++)dot(c,a+(h-a)*j/n,b+(k-b)*j/n)
       }
    }
    function poly(c,...q){
       let lo=96,hi=0
       const v=[]
       for(let i=0;i<q.length;i+=2){
          const [a,b]=pt(q[i],q[i+1]);v.push([a,b]);lo=min(lo,b);hi=max(hi,b)
       }
       for(let j=lo;j<=hi;j++){
          const xs=[]
          for(let k=0;k<v.length;k++){
             const [a,b]=v[k],[h,z]=v[(k+1)%v.length]
             if(j>=min(b,z)&&j<max(b,z))xs.push(R(a+(j-b)*(h-a)/(z-b)))
          }
          xs.sort((a,b)=>a-b)
          for(let k=0;k<xs.length;k+=2)for(let l=xs[k];l<=xs[k+1];l++)dot(c,l,j)
       }
       line(c,...q,q[0],q[1])
    }
    const p=(c,...q)=>{poly(c,...q);line('o',...q,q[0],q[1])}
    const e=(c,a,b,rx,ry=rx)=>ellipse(c,...pt(a,b),R(rx*scale),R(ry*scale))
    const d=(c,a,b)=>dot(c,...pt(a,b))
    return {p,l:line,f:poly,e,d,pt}
 }
 function ellipse(c,x,y,rx,ry){
    for(let j=-ry;j<=ry;j++){const h=R(rx*Math.sqrt(1-(j/(ry+.25))**2));for(let i=-h;i<=h;i++)dot(c,x+i,y+j)}
 }
 const {p,l,f,d,e}=local()
 function bar(x,y,X,Y,r,col='s',light=1){
    const k=local(x,y,Math.atan2(Y-y,X-x)),n=R(Math.hypot(X-x,Y-y))
    k.p(col+2,-1,-r,n+1,-r,n+1,r,-1,r)
    k.l(col+(3+light),0,-r+1,n,-r+1);if(r>2)k.l(col+3,0,-r+2,n,-r+2)
    if(r>1)k.l(col+1,0,r-1,n,r-1)
 }
 function disc(x,y,r,c='g',j='s'){
    e('o',x,y,r);e(c+2,x,y,r-1);e(c+4,x-1,y-1,r-2)
    if(r>3){e(c+1,x,y,r-3);e(j+3,x,y,r-4)}
    d(c+6,x-1,y-r+1)
 }
 function gem(x,y,r,c='f'){
    p(c+2,x,y-r,x+r-1,y,x,y+r,x-r+1,y)
    f(c+4,x,y-r+1,x+r-2,y,x,y+r-2)
    l(c+5,x-1,y-1,x,y-r+2);d(c+6,x,y-1)
 }
 function star(x,y,r,c='f'){
    l(c+4,x-r,y,x+r,y);l(c+5,x,y-r-1,x,y+r+1);d(c+6,x,y)
 }
 function spike(x,y,X,Y,r,col='g'){
    const k=local(x,y,Math.atan2(Y-y,X-x)),n=R(Math.hypot(X-x,Y-y))
    k.p(col+2,0,-r,n,0,0,r)
    k.f(col+4,1,-r+1,n-2,0,1,1);k.l(col+5,1,1-r,n-3,0);k.d(col+6,2,1-r)
 }
 function shard(x,y,X,Y,r,c='a'){
    const k=local(x,y,Math.atan2(Y-y,X-x)),n=R(Math.hypot(X-x,Y-y))
    k.p(c+2,-2,-r+1,n-6,-r,n,0,n-5,r,1,r)
    k.f(c+4,0,-r+2,n-6,1-r,n-2,0,n-6,1,0,0)
    k.l(c+6,1,2-r,n-6,1-r,n-2,0);k.l(c+3,1,1,n-6,2,n-2,1)
    k.d(c+5,n-6,2)
 }
 function scarf(x,y,len,wind,clr='r',h=7){
    const v=[],u=[]
    for(let i=0;i<=len;i++){
       const q=i/len,z=R(y+q*wind+q*(S(t-i*.19)*4+C(t*2-i*.23)*2))
       const w=R(h*(1-.5*q)+S(i*.34+t)*1.3)
       v.push(x-i,z);u.unshift(x-i,z+w)
    }
    p(clr+2,...v,...u)
    for(let i=1;i<len;i++){
       const a=v[i*2+1],b=u[(len-i)*2+1]
       l(clr+(C(.23*i-t)>.2?4:3),x-i,a+1,x-i,max(a+1,b-2))
       if(i%11<5)d(clr+5,x-i,a+1)
       if(i>len-4)d('g4',x-i,b-1)
    }
 }
 function sparks(x,y,col,scale=1){
    for(let i=0;i<10;i++){
       const a=i*2.4,r=((i/10+index/12)%1)
       const u=x+R(C(a)*r*scale*12),v=y+R(S(a)*r*scale*9)
       d(col+(r<.6?6:4),u,v)
       if(i%3===0)l(col+4,u,v,u+R(3*C(a)),v+R(3*S(a)))
    }
 }
 function leg(x,y,side,mass,metal,walk=1){
    const q=stride*side,up=attack||death?0:max(0,-C(t)*side)
    const fx=R(x+side*4+q*walk*10-3*up),fy=R(84-up*walk*7)
    const kx=R((fx+x)*.5+5+up*2),ky=R((fy+y)*.5-2),r=mass
    bar(x,y,kx,ky,r+1,'b');bar(kx,ky,fx,fy-5,r,'s')
    p('s2',fx-r,fy-7,fx+r-2,fy-6,fx+r+4,fy-3,fx+r+5,fy,fx-r,fy,fx-r-1,fy-3)
    l('s4',fx+1,fy-5,fx+r+2,fy-3);l('b3',fx-r+1,fy-1,fx+r+3,fy-1)
    bar(kx-r+1,ky+2,kx+r-2,ky+1,2,metal)
    p('s3',kx-r,ky-4,kx+1,ky-5,kx+r,ky-2,kx+r-1,ky+2,kx,ky+4,kx-r+1,ky+2)
    f('s2',kx+1,ky-3,kx+r-1,ky-2,kx+r-2,ky+1,kx,ky+3)
    l('s5',kx-r+2,ky-3,kx,ky-4);d('g5',kx-r+2,ky)
 }
 function fist(x,y,r,c='b'){
    const k=local(x,y)
    k.p(c+2,-r,-2,-r+2,-r,r-2,-r,r,0,r-1,r-1,0,r,1-r,r-2)
    for(let i=0;i<3;i++){
       const a=2*i-r+2;k.l(c+4,a,-r+1,a+1,-r+2);k.l(c+1,a,0,a+1,r-2)
    }
    k.l(c+3,1-r,-1,0,0,1,2);k.d(c+5,1-r,-1)
 }
 function melee(x,y,big){
    const ang=attack?[-.72,-1.04,-1.25,-1.33,-1.17,-.49,.18,.42,.49,.15,-.24,-.56][index]:-.74+.13*S(t+.6)
    const k=local(x,y,ang),m=big?'f':'v'
    const {p,l,f,d,pt}=k
    bar(...pt(-8,0),...pt(big?23:6,0),2,'b')
    disc(...pt(-8,0),3)
    if(!big){
       bar(...pt(5,-5),...pt(5,5),2,'g')
       if(w===0||w===2){
          const u=w===0?27:23
          p('s2',6,-3,14,-3,u,-7,u-4,0,15,4,7,3)
          f('s4',7,-2,16,-2,u-2,-5,u-5,-1,15,2,7,1)
          l('s6',8,2,15,3,u-5,0,u-2,-4)
          l('s3',8,-1,15,-1,20,-3)
          if(w===2){
             for(let i=0;i<3;i++)spike(...pt(8+4*i,-2),...pt(10+4*i,-7),2,'s')
             for(let i=0;i<3;i++)d('v5',10+3*i,0)
          }
          tip=pt(u,-7)
       }else if(w===1){
          bar(...pt(5,0),...pt(18,0),2,'g')
          p('s2',11,-4,20,-3,24,-8,24,4,16,10,9,10,14,5,14,1)
          f('s4',12,9,19,3,22,-3,23,3,16,9);l('s6',13,9,16,9,23,3)
          l('s5',12,-3,21,-2);gem(...pt(17,0),3,'v');tip=pt(23,4)
       }else{
          p('s3',6,-4,11,-5,18,-12,25,-12,20,-10,15,-3,13,3,14,8,7,5)
          f('s5',10,-2,15,-6,19,-11,22,-11,18,-8,13,-2,12,4,13,6)
          l('s6',8,-3,12,-4,18,-10,21,-11)
          p('s2',10,3,19,3,24,0,21,6,16,8,12,7);l('s5',15,7,20,5,22,3)
          tip=pt(24,0)
       }
       gem(...pt(5,0),3,m)
    }else{
       for(let i=7;i<=16;i+=4)bar(...pt(i,-2),...pt(i+1,2),1,'g')
       if(w===0){
          p('s2',13,-4,25,-3,28,-6,26,0,28,8,30,11,23,12,16,10,11,6,16,4)
          f('s3',18,-2,24,-2,24,3,27,9,20,8,14,6,18,4)
          l('s5',13,6,18,9,25,11,28,11);l('s4',19,-2,24,-2)
          spike(...pt(21,-2),...pt(23,-11),4,'s')
          l('r4',18,4,20,6,24,7);tip=pt(27,10)
       }else if(w===1){
          p('s2',5,0,6,-6,21,-7,28,-10,29,-1,25,6,7,6)
          f('s3',8,-4,20,-5,27,-8,24,1,7,4);f('s5',7,4,25,2,28,-5,28,-1,24,5,7,5)
          l('s6',12,5,24,5,27,1);l('s1',10,-2,21,-3)
          for(let i=0;i<3;i++)d('g4',10+i*5,-3)
          bar(...pt(5,-6),...pt(5,6),2,'g');tip=pt(28,-2)
       }else if(w===2){
          p('s2',12,-5,18,-8,25,-6,27,0,24,6,18,7,12,5)
          for(let i=-1;i<=1;i++)for(let q of [-1,1])spike(...pt(19+i*4,q*4),...pt(19+i*6,q*10),3,'g')
          spike(...pt(25,0),...pt(30,0),4,'s')
          l('s4',14,-4,24,-4);l('s1',14,3,24,3);tip=pt(29,0)
       }else{
          for(const q of [-1,1]){
             p('s2',14,q*2,22,q*2,26,q*9,28,q*13,18,q*12,10,q*7,16,q*6)
             f('s4',13,q*7,20,q*9,25,q*8,26,q*12,18,q*11)
             l('s6',13,q*8,19,q*11,25,q*12)
          }
          spike(...pt(21,0),...pt(29,0),4,'g');tip=pt(24,11)
       }
       if(w!==1){disc(...pt(19,0),5);gem(...pt(19,0),3,'f')}
    }
 }
 function greenskin(big){
    const skin=big?'j':'v',x=R((big?42:40)+3*hit+stride),y=(big?47:57)+bounce
    const Y=y-(big?19:13),X=x+(big?5:13)
    const hx=R(62+hit*2+stride*2+(attack?[0,4,9,10,6,0,0,0,0,0,0,0][index]:0)),hy=R(y+7+hit*4+S(t+.4)*2+min(0,hit*13))
    const {p,l,f,d,e,pt}=local(x,y)
    if(!big){
       scarf(X-7,Y+7,39,-6,'r',8);scarf(X-8,Y+9,35,7,'r',5)
    }else{
       scarf(X-10,Y+9,27,18,'r',11)
    }
    const mass=big?6:4
    leg(x+(big?7:2),y+9,1,mass,'b',big?.86:1.49)
    leg(x-(big?8:10),y+9,-1,mass,'g',big?.86:1.49)
    bar(x+10,y-4,hx-1,hy,mass+1,skin)
    melee(hx,hy,big)
    fist(hx,hy,mass,'b')
    // Plastron lamellaire, baudrier et pans de cuir.
    p('s2',-13,-8,3,-12,13,-5,11,6,15,15,3,19,-5,16,-17,18,-13,7)
    for(let i=0;i<3;i++){
       let v=-7+4*i
       f('s3',-6,v,9,v-1,10,v+1,1,v+4,-8,v+2)
       l('s1',-7,v+2,1,v+4,10,v+1);l('s4',-3,v+2,1,v+3,7,v+1)
    }
    bar(x+9,y-7,x-10,y+6,3,'b')
    p('r2',-4,7,8,7,8,18,3,22,-4,18);l('g4',-3,13,3,19,7,15);d('g5',3,16)
    bar(x-12,y+6,x+10,y+7,3,'b')
    for(let i=-2;i<=2;i++)d('g5',i*4,6)
    disc(x+2,y+7,4);gem(x+2,y+7,2,'r')
    const ax=x-(big?25:24)-R(stride*4),ay=R(y+(big?13:0)+C(t)*3)
    bar(x-12,y-4,ax,ay,mass+(big?4:1),skin)
    bar(ax+1,ay-3,ax-2,ay+1,mass+1,'s')
    fist(ax-2,ay+3,mass,skin)
    p('s2',-23,-6,-19,-13,-10,-15,-5,-9,-8,-2,-18,1,-24,-1)
    f('s3',-22,-7,-17,-12,-12,-13,-7,-9,-14,-8,-21,-4)
    l('s5',-21,-9,-18,-12,-13,-13);l('g4',-22,-2,-18,-1,-10,-4,-7,-8)
    d('g6',-19,-4);d('g6',-12,-6)
    if(big){
       for(let i=0;i<3;i++)spike(x-21+i*5,y-7-i*2,x-28+i*7,y-14-i*4,3,'g')
       disc(x-17,y-5,4);gem(x-17,y-5,3,'r')
       for(let i=0;i<2;i++)l('j4',-22+i*3,2,-23+i*3,5)
    }
    // Profil, oreilles fendues, anneaux et pommettes.
    if(big){
       p('s2',-33,-7,-31,-14,-23,-17,-14,-16,-8,-10,-11,-4,-19,1,-29,1,-35,-1)
       f('s3',-32,-7,-29,-13,-22,-16,-13,-14,-16,-11,-28,-8)
       l('s5',-30,-13,-22,-16,-18,-15);l('g4',-33,-3,-23,-3,-15,-6,-12,-10)
       for(let i=0;i<3;i++)spike(x-29+i*6,y-9-i*2,x-36+i*8,y-15-i*5,4,'g')
       disc(x-22,y-8,6);gem(x-22,y-8,4,'r')
       p('b2',-34,5,-27,4,-17,8,-20,15,-32,13)
       l('g4',-33,6,-29,5,-20,9);l('g3',-32,11,-22,13)
       for(let i=0;i<3;i++)d('g5',-30+i*4,8+i)
       fist(ax-2,ay+4,7,'j')
       p('b2',-13,10,12,10,15,19,7,17,2,23,-4,18,-9,21,-10,17,-17,18)
       for(let i=0;i<6;i++)l(i%2?'b4':'b3',-11+4*i,11,-13+4*i,15+i%3)
       p('r2',-2,10,8,10,6,20,1,22,-3,19);l('g4',-1,15,2,18,5,14);disc(x+2,y+7,5)
    }else{
       p('r2',-10,-9,17,-8,18,-2,7,4,-4,0)
       l('r4',-6,-6,6,1,16,-3);l('r5',-3,-4,6,-1)
       scarf(X-11,Y+5,35,-1,'r',6)
    }
    face(X,Y,big,skin)
 }
 function face(x,y,big,c){
    const {p,l,f,e,d,pt}=local(x,y,0,big?1.12:1)
    if(!big)scarf(x-9,y-7,25,-6,'r',4)
    p(c+2,9,-4,24,-10,21,-3,17,0,18,1,10,5)
    l(c+4,13,-4,22,-8,17,-2)
    p(c+3,-13,-7,-7,-13,5,-14,12,-11,15,-5,14,0,18,3,14,5,13,10,7,14,-3,14,-10,8,-14,2)
    f(c+4,-10,-6,-5,-11,6,-12,12,-10,13,-7,7,-4,8,3,4,7,-5,6,-10,1)
    f(c+2,-12,-5,-7,-2,-3,4,0,10,8,12,1,13,-9,8)
    p(c+3,-9,-3,-18,-6,big?-27:-31,big?-9:-11,-25,-3,-22,0,-23,1,-15,6,-10,6)
    f(c+4,-27,-8,-17,-4,-12,0,-16,3,-23,-2)
    f(big?'b2':'b3',-25,-6,-16,-2,-12,2,-17,1)
    l(c+5,big?-25:-28,big?-8:-9,-20,-6,-15,-4)
    e('o',-17,5,3,4);e('g4',-17,5,2,3);e(c+1,-17,5,1,2);d('g6',-18,3)
    if(big){d('g5',-21,-1);d('g5',-24,-3)}
    p(c+2,-6,5,3,6,9,4,15,6,15,12,10,big?17:13,0,big?16:13,-5,10)
    f(c+3,-4,7,5,6,13,6,13,11,9,13,3,13)
    l(c+4,2,10,11,9);l('o',-4,6,1,8,11,7,15,5)
    for(const i of [0,11]){
       const h=big?7:4
       p('g5',i-2,9,i-2,8-h,i+1,7,i+2,9);l('g6',i-1,5-h/2,i,8)
    }
    for(const i of [0,11]){
       const s=i===0?1:-1
       f('o',i-6*s,-4,i+4*s,-1,i+3*s,3,i,4,i-4*s,2)
       f('f4',i-3*s,0,i+2*s,1,i+2*s,2,i,3,i-2*s,2)
       d('f6',i,1);l(c+5,i-5*s,-5,i+2*s,-2)
       l(c+1,i-5*s,2,i-2*s,4)
    }
    f(c+4,5,-1,7,-1,11,4,6,5,4,4);l(c+1,4,4,7,5,11,4)
    l(c+5,6,0,8,3);d('o',7,4);d('o',10,4)
    if(big){
       p('j2',-8,4,-3,6,6,7,15,4,18,8,16,14,10,17,-3,16,-7,11)
       f('j3',-4,7,4,9,16,6,15,11,8,14,0,13)
       l('j4',-3,9,3,11,13,9);l('o',-5,6,1,8,12,7,16,5)
       for(let i of [-3,14]){
          const a=i===14?1:-1
          p('g4',i-2,10,i-2,5,i+3*a,-1,i+2,8,i+1,11)
          l('g6',i,9,i+a,5,i+2*a,2)
       }
       f('j3',2,3,7,1,10,3,11,5,4,5);l('j5',3,3,7,2,9,3)
       l('j1',4,4,5,5);l('j1',9,4,8,5);l('g5',6,5,6,7,8,7,8,6)
       l('j1',-7,-3,-3,4);l('j5',-6,-3,-2,4)
       p('s1',-5,12,2,15,9,15,13,12,12,17,7,19,6,17,3,19,-3,16)
       l('s3',0,15,4,16,8,16)
    }
    if(!alt&&!big){
       p('r2',-14,-5,-14,-10,-4,-13,8,-13,14,-10,15,-5,6,-6,-5,-5)
       f('r3',-13,-9,-5,-12,9,-12,12,-10,0,-10,-10,-7)
       l('r4',-11,-9,-3,-11,7,-11);l('r4',-9,-6,-4,-7,8,-8)
       disc(x+6,y-9,4);gem(x+6,y-9,3,'v')
    }else if(!alt){
       p('s2',-13,-5,-10,-12,1,-15,12,-12,15,-6,11,-5,0,-7)
       for(let i=0;i<6;i++){
          const a=-11+4*i,b=-11-R(3*S(i*.58)),z=b-4-R(3*S(i*.65)+1.2*S(t+i))
          p('r2',a-2,b,a-5,z+1,a-1,z+4,a+1,z,a+3,b)
          f('r3',a-1,b-2,a-3,z+3,a,z+5,a+1,z+2,a+2,b-2)
          l('r5',a-4,z+2,a,z+6)
       }
       l('g4',-11,-9,0,-12,11,-10)
    }else{
       if(!big)scarf(x-6,y-16,23,-3,'r',7)
       p('s2',-14,-3,-15,-10,-9,-16,-2,-18,9,-17,15,-12,17,-5,8,-4,5,-2,-4,-5)
       f('s3',-12,-9,-8,-15,0,-17,8,-16,13,-12,1,-13,-9,-8)
       l('s5',-11,-11,-7,-15,0,-17,7,-16)
       l('g4',-13,-5,-5,-7,5,-5,15,-7)
       p('g2',0,-17,6,-18,9,-13,8,-5,6,-1,4,-5,4,-12)
       l('g5',3,-16,5,-13,6,-4);d('g6',6,-12)
       p('s2',-13,-6,-7,-5,-6,4,-9,9,-13,6)
       l('s4',-12,-4,-10,5,-8,6);disc(x-10,y-4,3)
       if(big)for(let s of [-1,1]){
          p('g3',s*10,-12,s*17,-14,s*21,-21,s*22,-14,s*19,-8,s*13,-5)
          l('g5',s*12,-12,s*18,-13,s*20,-16);l('g1',s*16,-11,s*18,-9)
       }
    }
 }
 function machine(){
   const x=38+R(hit*3),y=56+bounce
   const {p,f,d,l,e,pt}=local(x,y)
   function legs(side){
      for(const q of [-1,1]){
         let a=side*q,k=R(5*stride*a),up=attack||death?0:R(max(0,C(t)*a)*7)
         const u=x+q*(side===1?20:13)+k,v=y+7-up,z=u+q*6
         bar(x+q*10,y+6,u,v,4,'g')
         bar(u,v,z,80-up,3,'s')
         bar(u-q*2,v,u+q*3,75-up,2,'g')
         disc(u,v,5,'g','r')
         spike(z,78-up,z+q*5,84-up,4,'s')
         bar(z-2,80-up,z+2,79-up,2,'g')
      }
   }
   legs(-1)
   // Réservoir dorsal, mèche vive et soupapes de sécurité.
   bar(x-20,y-9,x-26,y-25,4,'g')
   bar(x-30,y-25,x-22,y-27,2,'s')
   for(let j=0;j<4;j++){
      const n=(j/4+index/12)%1,i=-26+R(3*S(tau*n)+2*C(t+j)),v=-29-R(12*n)
      e(n<.55?'s5':'s4',i,v,1+R(2*n),1);d('s6',i,v-1)
   }
   e('o',-16,-11,15,16);e('s2',-16,-11,14,15);e('s3',-18,-14,12,11)
   f('s4',-28,-17,-24,-23,-18,-25,-14,-23,-23,-19,-27,-12)
   l('s6',-26,-19,-23,-22,-21,-22);l('s1',-29,-11,-27,-6,-21,-3)
   bar(x-15,y-24,x-15,y-30,4,'g')
   l('o',-15,-31,-18,-37,-16,-41);l('g5',-14,-31,-17,-37,-15,-41)
   const z=R(2*C(2*t))
   p('r2',-17,-39,-20,-44,-16,-43,-15+z,-51,-11,-45,-11,-42,-13,-39)
   f('f4',-16,-40,-17,-44,-15,-43,-14+z,-47,-13,-42,-14,-40)
   star(x-15,y-42,2)
   for(let j=0;j<4;j++)d(j%2?'f4':'g6',-14+R(6*S(t+j*2)),-43-R((index+j*4)%8))
   p('b2',-23,-3,-9,-9,15,-9,22,-4,25,11,14,19,-12,19,-25,11)
   // Pilote sous capuche ou scaphandre de soudeur.
   const Y=y-22+R(S(t+.5))
   function pilot(){
     const {p,l,f,d,e,pt}=local(x+6,Y)
     if(!alt){
        p('r1',-16,13,-15,2,-12,-6,-15,-11,-25,-12,-18,-17,-9,-19,0,-18,11,-11,16,-3,15,8,7,14,-4,15)
        f('r3',-22,-13,-16,-16,-7,-18,1,-17,9,-11,14,-5,4,-8,-4,-7,-12,-1,-11,-9,-14,-13)
        f('r4',-17,-15,-10,-17,-4,-17,3,-14,-7,-14,-11,-11)
        l('r5',-13,-16,-7,-17,-4,-17);l('r2',-9,-12,-3,-11,3,-13)
        p('s0',-10,6,-9,-2,-5,-6,5,-8,13,-4,15,4,10,12,0,14)
        l('g4',-12,9,-10,-2,-5,-7,4,-9,13,-5)
        l('r4',-14,4,-14,11,-11,14)
        disc(...pt(-22,-12),3)
     }else{
        e('o',0,-2,18,16);e('g2',0,-2,17,15);e('g3',-2,-4,15,12);e('g4',-3,-6,12,10)
        l('g5',-15,-7,-9,-13,-4,-15,1,-15)
        bar(...pt(-3,-16),...pt(3,-16),3,'s')
        p('s1',-12,-6,13,-8,17,-4,16,6,9,13,-7,14,-14,7)
        l('g5',-9,-5,1,-6,13,-7,15,-4)
        disc(...pt(-14,2),6,'g','s');d('s5',-14,1)
        for(let i=0;i<3;i++)l('s3',-9+5*i,-9,-7+5*i,-14)
     }
     for(const i of [-2,10]){
        const v=i<0?1:0
        e('o',i,v,7);e('g3',i,v,6);e('g5',i-1,v-1,5);e('s0',i,v,5)
        e('f2',i,v,4);e('f4',i-1,v-1,3)
        f('f5',i-3,v-1,i-1,v-3,i+2,v-2,i-1,v+2)
        d('f6',i-1,v-2);d('g6',i+3,v+2)
        if((index+i)%12===0)star(x+6+i,Y+v,5)
     }
     p('s2',-2,8,3,4,8,5,11,10,8,15,2,15)
     for(let i=0;i<3;i++){l('s4',1+3*i,8,1+3*i,12);l('o',2+3*i,8,2+3*i,11)}
     l('s5',0,7,3,5,7,6)
     p('r2',-14,9,-7,13,5,16,12,14,8,20,-8,19,-14,16)
     l('r4',-12,12,-7,15,3,17)
   }
   pilot()
   p('s2',-23,-2,-11,-5,-3,-1,18,-2,22,6,18,14,5,19,-13,15,-23,10)
   f('s3',-9,-3,3,0,17,-1,19,3,1,6,-12,3)
   l('g4',-8,-2,2,1,17,0,20,4);l('g2',-12,13,6,17,16,14)
   for(let i=0;i<4;i++){l('o',-4+4*i,6,-3+4*i,11);l('s4',-3+4*i,6,-2+4*i,11)}
   legs(1)
   // Volant à dents de la chaudière.
   for(let j=0;j<8;j++){
       const a=j*PI/4+t
       bar(...pt(-16+9*C(a),2+9*S(a)),...pt(-16+11*C(a),2+11*S(a)),2,'g')
   }
   disc(...pt(-16,2),11,'g','s')
   gem(...pt(-16,2),7,'f');star(...pt(-16,2),3)
   for(let j=0;j<4;j++)d('g6',-16+R(8*C(t+j*PI/2)),2+R(8*S(t+j*PI/2)))
   const u=x+R(28+hit*4),v=y+3+R(1.7*S(t+.2))
   bar(x+14,y+3,u+1,v,6,'s')
   bar(x+19,v-6,x+19,v+6,3,'g')
   bar(u-1,v-6,u-1,v+6,2,'g')
   disc(x+14,y+3,5,'g','r')
   const a=local(u,v)
   if(w===0){
      a.p('s3',1,-7,20,0,1,7)
      a.f('s5',2,-5,16,0,2,-1)
      for(let j=0;j<4;j++){
         const k=R(j*4+(index%4)),h=R((18-k)*.3)
         a.l('s1',k,-h,k+3,h);a.l('s6',k+1,-h,k+2,0)
      }
      tip=[u+20,v]
   }else if(w===1){
      a.p('g2',1,-7,7,-9,13,-6,13,6,7,9,1,7)
      for(let i=-1;i<=1;i++)spike(u+11,v+i*5,u+19,v+i*6,3,'s')
      a.l('g5',2,-6,7,-8,11,-6);bar(u+6,v-7,u+6,v+7,2,'s');gem(u+6,v,4)
      tip=[u+19,v]
   }else if(w===2){
      for(let i=0;i<12;i++){
         const z=local(u+9,v,t+i*PI/6)
         z.p('s4',6,-2,13,1,7,3);z.d('s6',9,0)
      }
      disc(u+9,v,9,'s','s');disc(u+9,v,5,'g','r')
      for(let j=0;j<3;j++)a.d('s6',9+6*C(t+j*tau/3),6*S(t+j*tau/3))
      tip=[u+20,v]
   }else{
      const k=R(4*hit+S(t*2))
      for(let q of [-1,1]){
         a.p('g2',0,0,3,-q*8,12,q*(-11+k),19,q*(-4+k),12,q*(-6+k),7,-q*4,5,0)
         a.l('g5',2,q*-4,4,-q*8,12,q*(-10+k),17,q*(-6+k))
         a.l('s5',12,q*(-6+k),18,q*(-5+k))
      }
      disc(u+3,v,5);tip=[u+19,v]
   }
 }
 function rock(x,y,r,h,seed=1,hot=false){
   const {p,f,d,l}=local(x,y),a=2+seed%3
   p('d2',-r,-h+a,-r+4,-h,r-4,-h+1,r,-h+5,r-1,h-3,r-4,h,-r+3,h-1,-r,h-5)
   f('d3',1-r,1-h+a,4-r,1-h,r-4,2-h,r-2,4-h,r-6,1,1-r,h-5)
   f('d4',2-r,2-h+a,5-r,1-h,r-5,2-h,r-6,4-h,0,4-h,2-r,7-h)
   l('d5',2-r,1-h+a,4-r,1-h,0,1-h)
   f('d1',r-2,5-h,r-2,h-4,r-4,h-1,4-r,h-2,r-5,h-5)
   d('d5',4-r,3-h);d('d2',3-r,1);d('d4',6-r,-1);d('d2',1,-h+3)
   if(hot){
      l('o',-r,1,-3,3,1,-2,4,0,r,-3)
      l('f3',1-r,2,-3,4,1,-1,4,1,r-2,-2)
      l('f4',-3,4,1,-1,3,0);d('f6',1,-1)
      l('f2',-3,4,-2,h-2)
   }
 }
 function basalt(){
   const x=41+R(3*hit+stride), y=49+bounce
   const {p,l,f,d,e,pt}=local(x,y)
   for(let q of [1,-1]){
      const a=x+q*13+R(stride*q*6),b=81-R(attack||death?0:max(0,q*C(t))*5)
      rock(a,b-11,9,10,1,true)
      rock(a+2,b-2,12,6,3)
      for(let j=0;j<3;j++)rock(a-3+6*j,b+1,3,4,j)
   }
   for(let i=0;i<5;i++){
      const u=-26+i*9,Y=-28-R(S(i*.65)*12)
      shard(...pt(u,-11),...pt(u-6,Y),6,'d')
      l('f3',u-5,-17,u-4,-23,u-6,-24)
   }
   bar(...pt(12,-7),...pt(26,3),9,'d')
   rock(...pt(22,-6),10,10,1,true)
   rock(...pt(-1,1),22,18,3,true)
   for(let i=-1;i<=1;i++)rock(...pt(1+11*i,15),6,6,3)
   bar(...pt(-18,10),...pt(16,11),3,'b');disc(...pt(2,11),6);gem(...pt(2,11),5)
   for(let i=0;i<2;i++){
      const u=-12+i*16
      rock(...pt(u,-3),10,9,i,true)
   }
   // Épaule fracturée et poing en quatre blocs.
   const dy=R(2*S(t+1)+hit*3)
   bar(...pt(-18,-6),...pt(-25,13+dy),10,'d')
   rock(...pt(-23,-10),13,13,1,true)
   for(let j=0;j<3;j++)shard(...pt(-31+6*j,-16),...pt(-37+8*j,-24-5*j),4,'d')
   l('d5',-34,-13,-30,-16,-24,-17)
   rock(...pt(-26,5+dy),10,8,2,true)
   bar(...pt(-35,10+dy),...pt(-16,9+dy),3,'g')
   rock(...pt(-25,17+dy),11,9,1)
   for(let i=0;i<4;i++)rock(...pt(-33+5*i,20+dy),3,5,i)
   // Le foyer est visible derrière la visière de basalte.
   const X=x+7,Y=y-17+R(S(t+.5))
   function mask(){
      const {p,l,f,d,e,pt}=local(X,Y)
      rock(X,Y,16,15,2)
      for(let q of [-1,1]){
         if(!alt){
            p('g2',q*12,-8,q*18,-13,q*24,-22,q*23,-12,q*21,-7,q*15,-2)
            f('g3',q*13,-8,q*20,-14,q*22,-18,q*20,-9,q*16,-6)
            l('g5',q*14,-8,q*20,-14,q*22,-18);l('g1',q*17,-9,q*19,-6)
         }else{
            shard(...pt(q*13,-7),...pt(q*20,-17),5,'s')
            p('s2',q*16,-9,q*19,-4,q*18,11,q*13,14,q*11,4)
            l('g4',q*16,-7,q*17,-2,q*16,9)
            disc(...pt(q*15,4),3)
         }
      }
      if(alt){
         p('s2',-16,-5,-16,-11,-10,-17,9,-18,15,-12,16,-7,4,-4,-1,-3)
         f('s3',-14,-10,-10,-16,5,-17,3,-12,-12,-8)
         l('s5',-13,-11,-9,-15,2,-16)
         for(let j=0;j<3;j++)bar(...pt(-8+j*9,-13),...pt(-10+j*10,-19),3,'g')
         gem(...pt(2,-11),6,'f')
      }else{
         for(let j=0;j<4;j++)rock(...pt(-10+j*6,-12),4,5+j%2,1)
      }
      p('s0',-13,-5,2,-8,14,-5,15,2,6,7,-4,6,-13,1)
      p('f1',-10,-2,1,-6,12,-2,9,2,2,5,-6,2)
      f('f3',-7,-2,2,-5,11,-2,4,3,-2,2)
      f('f5',-3,-2,2,-4,7,-2,4,1,0,2);l('f6',2,-4,2,2);d('f6',3,-2)
      if(attack||index%12<3)star(...pt(2,-2),5)
      for(let q of [-1,1]){
         l(alt?'g4':'d5',q*13,-6,2+q*3,-8)
         spike(...pt(q*10,10),...pt(q*13,2),3,'g')
      }
      rock(...pt(1,11),10,5,1)
      l('o',-7,10,-3,9,2,11,7,9);l('f3',-4,10,0,11,6,10);d('f6',1,11)
   }
   mask()
   const hx=x+17-R(hit*7),hy=y+10+R(2*C(t)+hit*4)
   const theta=attack?[-.9,-1.22,-1.52,-1.55,-1.22,-.52,.46,.58,.52,.33,-.60,-.81][index]:-.86+.055*C(t)
   const k=local(hx,hy,theta)
   bar(...k.pt(-13,0),...k.pt(23,0),3,'b')
   disc(...k.pt(-12,0),4)
   for(let i of [-8,10,14])bar(...k.pt(i,-3),...k.pt(i,3),2,'g')
   const m=local(...k.pt(21,0),theta)
   if(w===0){
      m.p('d2',-8,-10,-5,-14,8,-14,10,-10,10,12,7,15,-6,15,-9,10)
      m.f('d3',-7,-9,-4,-13,6,-13,4,10,-7,10)
      for(let q of [-1,1]){
         bar(...m.pt(-8,q*10),...m.pt(9,q*10),3,'s')
         m.l('g4',-7,q*7,8,q*7);m.l('d5',-5,3*q,-5,7*q)
      }
      gem(...m.pt(0,0),7)
   }else if(w===1){
      for(let q of [-1,1])shard(...m.pt(0,q*3),...m.pt(3,q*16),6,'d')
      for(let q of [-1,1])shard(...m.pt(2,q*3),...m.pt(10,q*9),4,'d')
      disc(...m.pt(0,0),10,'d','d');gem(...m.pt(1,0),7)
      m.l('f4',-4,-2,-1,-5,2,-10);m.l('f4',-2,4,3,12)
   }else if(w===2){
      m.p('s2',-6,-6,1,-11,7,-10,13,-1,11,7,5,13,-6,6)
      for(let j=0;j<3;j++){
         spike(...m.pt(j*4-3,5+j),...m.pt(j*4-2,13+j*2),3,'g')
         m.l('s4',j*4-3,5+j,j*4-2,1)
      }
      m.l('g4',-5,-5,1,-10,6,-9,11,-1);disc(...m.pt(2,-1),7);gem(...m.pt(2,-1),5)
   }else{
      m.p('d3',-5,-4,7,-5,9,1,11,11,7,16,-6,13,-13,7,-6,6)
      spike(...m.pt(2,-2),...m.pt(6,-15),6,'d')
      m.f('f3',-9,8,3,10,9,7,10,11,7,15,-4,12)
      m.l('f5',-8,9,4,13,8,13);m.l('f6',2,14,7,15)
      m.l('f4',3,2,0,6,3,8,0,12);disc(...m.pt(1,-1),5)
   }
   rock(hx,hy,8,7,2,true)
   tip=m.pt(0,13)

 }
 function ice(){
   const x=45+R(2*hit+stride), y=49+bounce
   const {p,f,d,l,e,pt}=local(x,y)
   const sway=R(S(t+.5)*2)
   for(let q of [-1,1]){
      const u=x+q*12+R(stride*q*7),v=83-(attack||death?0:R(max(0,C(t)*q)*6))
      bar(u,y+9,u,v-5,8,'a')
      bar(u-8,v-10,u+6,v-10,3,'g')
      const a=local(u,v)
      a.p('i2',-9,-6,-1,-9,7,-6,12,-2,10,1,-9,1)
      for(let j=0;j<3;j++)spike(u-2+4*j,v-3,u+1+4*j,v+1,3,'i')
      a.l('a4',-8,-4,1,-8,6,-6)
   }
   for(let i=0;i<8;i++){
      const u=-22+i*6
      shard(...pt(u,1),...pt(u-6+sway,21+R(5*S(2*i+t))),5,'i')
   }
   p('a2',-21,-11,-6,-17,12,-15,21,-4,16,10,18,19,4,22,-14,21,-24,14)
   for(let i=0;i<5;i++){
      const a=-18+i*7
      p('a3',a,1,a+8,1,a+6,17,a+2,22,a-2,16)
      l('a4',a+1,5,a,15,a+2,19);d('i6',a+2,14)
   }
   bar(...pt(-17,9),...pt(15,9),3,'g')
   p('i1',-5,8,7,8,9,21,2,30,-6,24)
   l('g4',-4,10,-4,22,2,28,8,21);gem(...pt(2,18),6,'a')
   // Bras libre : paume ouverte et orbite de cristaux.
   const u=x+26+R(2*hit),v=y-1+R(3*C(t)+hit*4)
   bar(...pt(12,-5),u-3,v+5,9,'a')
   bar(u-8,v-3,u-9,v+9,4,'g')
   for(let i=0;i<3;i++)shard(u-8+i*4,v+4,u-4+i*4,v+14-i,3,'a')
   const h=local(u,v)
   for(let j=0;j<3;j++){
      const A=6+3*j,B=-4-j%2
      h.p('a3',-2,j*2,A-2,j,A,B,A+2,B+5,A-1,4+j*2,0,9)
      h.l('a5',A-1,1,A,B+1)
   }
   h.p('a3',-7,1,-5,-5,-1,-6,-1,-2,2,1,7,2,6,6,-1,8,-6,5)
   h.l('a5',-6,1,-5,-4,-2,-5);h.l('a4',-3,3,3,5,6,4)
   const orb=local(u+6,v-10+R(S(2*t)))
   const sz=attack?R(5+3*hit):4
   for(let j=0;j<3;j++){
      const a=t*2+j*tau/3,r=sz+4
      const [U,V]=orb.pt(C(a)*r,S(a)*(r-1))
      star(U,V,1,'a')
      orb.l('a4',C(a-.6)*r,S(a-.6)*(r-1),C(a-.3)*r,S(a-.3)*(r-1))
   }
   gem(...orb.pt(0,0),sz+1,'a')
   star(...orb.pt(0,0),sz-1,'a')
   tip=orb.pt(0,0)
   // Pelisse d'hiver : mèches séparées en pointes, devant les spallières.
   for(let j=0;j<6;j++){
      const u=-23+7*j
      shard(...pt(u,-11),...pt(u-8,-21-R(S(j*.77)*6)),5,'a')
   }
   p('i3',-29,-3,-26,-13,-18,-20,2,-23,14,-20,20,-13,23,-6,18,-8,21,0,14,-4,15,4,4,-1,-8,2,-20,6,-19,-2,-27,4)
   f('i5',-27,-5,-24,-12,-15,-19,7,-19,15,-17,19,-9,13,-12,16,-5,9,-9,5,-4,-5,-6,-14,-1,-12,-8,-21,-3,-18,-11)
   l('i6',-24,-10,-21,-15,-14,-19,-6,-19)
   bar(...pt(-15,-4),...pt(-22,12),8,'a');disc(...pt(-18,1),7,'g','a')
   gem(...pt(-18,1),5,'a')
   // Bois de givre ou couronne de glace.
   const X=x+3,Y=y-17+R(S(t)*1.5)
   function frost(){
      const {p,l,f,d,pt}=local(X,Y)
      for(let q of [-1,1]){
         if(!alt){
            p('a3',q*9,-4,q*18,-11,q*19,-24,q*22,-20,q*23,-13,q*27,-16,q*32,-27,q*33,-17,q*30,-10,q*24,-6,q*22,-1,q*14,2)
            f('a5',q*12,-5,q*19,-10,q*20,-21,q*21,-12,q*20,-9,q*29,-15,q*31,-21,q*31,-16,q*28,-11,q*22,-7,q*15,-2)
            l('i6',q*13,-6,q*19,-11,q*20,-21)
            l('i6',q*23,-12,q*28,-15,q*31,-22)
            d('a6',q*25,-10)
         }else{
            for(let j=0;j<3;j++){
               shard(...pt(q*(8-j*4),-7),...pt(q*(21-j*8),-17-j*4),5,'a')
            }
         }
      }
      p('i4',-14,-9,-9,-14,2,-16,11,-12,17,-5,15,4,18,10,10,16,0,19,-13,14,-18,18,-16,8,-21,10,-16,-2)
      f('i6',-13,-8,-6,-13,2,-14,11,-10,14,-6,8,-8,2,-4,-6,-6,-14,2,-13,-3,-17,1)
      p('a1',-11,-4,-5,-8,5,-9,13,-6,15,1,11,8,3,11,-8,6)
      l('a3',-10,-3,-5,-6,5,-7,11,-6)
      for(const q of [-1,1]){
         const u=3+q*6
         f('a4',u-4*q,0,u+4*q,-4,u+2*q,1,u,2)
         l('a6',u-2*q,0,u+3*q,-2);d('a6',u,1)
         l('i6',u-4*q,-3,u+3*q,-6,u+7*q,-6)
      }
      for(let i=0;i<7;i++){
         const a=-10+i*4,len=R(18+10*S(i*.55)+2*S(t+i))
         const b=a-4+R(2*S(t+i))
         p('a3',a-3,5,a+3,4,a+4,12,b,len,b-3,14)
         f('i4',a-2,6,a+2,6,a+1,14,b,len-3,b-1,13)
         l('i6',a-1,7,a-1,12,b,len-6)
         if(i===1||i===5){bar(...pt(a-4,13),...pt(a+1,14),2,'g');d('g6',a-2,13)}
      }
      for(const q of [-1,1]){
         p('i4',3,4,4+q*7,3,4+q*13,7,4+q*16,14,4+q*7,11,3,7)
         f('i6',3,5,4+q*8,4,4+q*12,8,4+q*8,7,4+q*10,10)
      }
      p('a2',0,2,4,-1,8,4,6,6,1,6);l('a4',1,3,4,1,6,4)
      if(alt){
         p('i1',-16,-9,-14,-14,-6,-17,6,-17,14,-14,17,-8,5,-4,-3,-7)
         f('i3',-14,-11,-10,-15,4,-16,11,-13,0,-12,-9,-9)
         l('g5',-15,-9,3,-6,16,-9);l('i5',-11,-14,-5,-16,6,-16)
      }
      gem(...pt(3,-10),7,'a');l('i6',3,-15,3,-9)
   }
   frost()
   // La main gauche manie un catalyseur, sans masquer le geste de la droite.
   const hx=x-27+R(2*stride),hy=y+12+R(2*C(t))
   const a=local(hx,hy,-.11+.03*C(t))
   bar(...a.pt(0,22),...a.pt(0,-29),2,'g')
   for(let j of [-19,-11,11,19])bar(...a.pt(-2,j),...a.pt(2,j),2,'a')
   const b=local(...a.pt(0,-30))
   if(w===0){
      shard(...b.pt(0,2),...b.pt(0,-20),5,'a')
      for(let q of [-1,1])shard(...b.pt(q*3,2),...b.pt(q*9,-10),4,'i')
   }else if(w===1){
      for(let q of [-1,1]){
         b.p('g2',q*2,3,q*9,-3,q*10,-10,q*5,-17,q*6,-8,0,-3)
         b.l('g5',q*2,0,q*8,-5,q*8,-11,q*6,-14)
      }
      gem(...b.pt(0,-11),6,'a');star(...b.pt(0,-11),3,'a')
   }else if(w===2){
      b.p('a2',-3,3,-10,-2,-11,-12,-7,-17,3,-12,8,-13,12,-9,8,-6,6,-2,10,2,2,1)
      b.f('a4',-9,-3,-10,-10,-7,-15,-4,-9,7,-11,10,-9,4,-8,-5,-6,-4,1)
      b.l('i6',-5,-10,6,-12,10,-9);b.l('i6',-8,-4,-9,-11,-7,-15)
      for(let j=0;j<3;j++)shard(...b.pt(1+j*3,-6),...b.pt(1+j*3,1-j),2,'i')
   }else{
      for(let i=0;i<6;i++){
         const z=local(...b.pt(0,-9),i*PI/3+S(t)*.18)
         shard(...z.pt(1,0),...z.pt(10,0),3,'a')
      }
      disc(...b.pt(0,-9),6);gem(...b.pt(0,-9),5,'a')
   }
   disc(...b.pt(0,2),5,'g','s');gem(...b.pt(0,2),3,'a')
   fist(hx,hy,6,'a')
   bar(hx-5,hy-5,hx+4,hy-6,2,'i')
   for(let i=0;i<4;i++){
      const k=(i*.25+index/24)%1
      if(k>.12&&k<.93)star(8+R(i*22+3*S(t+i)),R(56+k*34),i%2,'a')
   }
 }
 if(family===0||family===1)greenskin(family===1)
 if(family===2)machine()
 if(family===3)basalt()
 if(family===4)ice()
 if(death){
   const old=Buffer.from(buf);buf.fill(0)
   for(let y=0;y<96;y++)for(let x=0;x<96;x++){
      const i=(x+y*96)*4
      if(!old[i+3])continue
      const edge=88-index*9+(x*19+y*13)%11
      if(y<edge)old.copy(buf,i,i,i+4)
      else if(y<edge+15 && (x*29+y*17)%7===0){
        const j=R(x+S(y+index*.5)*index*.7),k=y-R((y-edge)*1.6)
        if(k>0&&j>=0&&j<96)dot(['v5','r4','g5','f5','a5'][family],j,k)
      }
   }
 }
 return {pixels:buf,tip,clipped}
}
