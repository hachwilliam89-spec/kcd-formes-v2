import { SCENERY_FRAMES, type Scenery } from './scenery'

const ink='#362333', oak='#724035', plank='#b1683e', honey='#ebac59'
const gold='#ffc570', ivory='#fff0bb', sand='#ecaf64', clay='#aa5736', umber='#753939'
const night='#2a2941', slate='#484661', steel='#77869d', frost='#aecfe0', snow='#f2f5e9'
const red='#ba3630', scarlet='#f26737', teal='#288d89', mint='#8ce1c3'
const shadow='#25162966'
type Point = [number, number]

// Le même dessin sert aux miniatures et aux images d'animation de Phaser.
export function paintScenery(ctx: CanvasRenderingContext2D, prop: Scenery, frame=0) {
    const {kind}=prop
    const w=prop.w*2, h=prop.h*2
    const t=frame*Math.PI*2/SCENERY_FRAMES
    const round=Math.round
    ctx.save()
    ctx.beginPath()
    ctx.rect(0,0,w,h)
    ctx.clip()
    function box(x:number,y:number,width:number,height:number,color:string) {
        ctx.fillStyle=color
        ctx.fillRect(round(x),round(y),round(width),round(height))
    }
    function line(x:number,y:number,u:number,v:number,color:string,size=1) {
        const n=Math.max(Math.abs(x-u),Math.abs(y-v),1)
        for(let i=0;i<=n;i++)box(x+(u-x)*i/n,y+(v-y)*i/n,size,size,color)
    }
    function oval(x:number,y:number,a:number,b:number,c:string) {
        for(let j=-b;j<=b;j++){
            const r=round(a*Math.sqrt(1-(j/(b+.25))**2))
            box(x-r,y+j,2*r+1,1,c)
        }
    }
    // Polygones convexes remplis ligne par ligne, sans anticrénelage.
    function face(c:string,...points:Point[]) {
        const rows=points.map(p=>p[1])
        for(let j=Math.min(...rows);j<=Math.max(...rows);j++){
            const xs:number[]=[]
            points.forEach(([a,b],i)=>{
                const [u,v]=points[(i+1)%points.length]
                if(j<Math.min(b,v)||j>Math.max(b,v))return
                if(b===v)xs.push(a,u)
                else xs.push(a+(u-a)*(j-b)/(v-b))
            })
            const left=round(Math.min(...xs))
            box(left,j,round(Math.max(...xs))-left+1,1,c)
        }
    }
    function glow(x:number,y:number,r:number,c=gold) {
        oval(x,y,r,r,c+'15')
        oval(x,y,r-2,r-2,c+'24')
        oval(x,y,2,2,c+'55')
        box(x-1,y-1,3,3,c)
        box(x,y-1,1,2,ivory)
    }
    function smoke(x:number,y:number) {
        for(let i=0;i<5;i++){
            const a=(frame/SCENERY_FRAMES+i/5)%1
            oval(x+7*a+Math.sin(7*a),y-a*11,1+round(3*a),1+round(a),
                'rgba(255,235,207,'+(.55*(1-a))+')')
        }
    }
    function stone(x:number,y:number,n:number,m:number) {
        box(x,y,n,m,umber)
        box(x+1,y+1,n-2,m-2,clay)
        box(x+1,y+1,n-4,m-2,sand)
        box(x+1,y+1,n-4,1,ivory)
        box(x+n-4,y+2,1,m-3,'#d58647')
        box(x+2,y+m-2,2,1,'#ce763b')
    }
    function pillar(x:number,base:number,n:number) {
        stone(x-7,base-4,15,5)
        for(let i=0;i<n;i++) stone(x-4,base-8-i*5,10,6)
        const y=base-8-(n-1)*5
        stone(x-6,y-3,14,5)
        box(x-4,y+2,9,2,teal)
        line(x-3,y+2,x+1,y+2,mint)
        line(x-2,y+5,x-2,base-5,'#ffdb85')
        box(x+2,y+5,1,base-y-9,'#bb6533')
        line(x+1,y+6,x-1,y+9,umber)
    }
    function pennant(x:number,y:number) {
        box(x-1,y,2,19,ink)
        box(x,y,1,18,honey)
        box(x-1,y,3,2,gold)
        for(let i=1;i<=13;i++){
            const yy=y+2+round(Math.sin(t-i*.48)*i*.12)
            const len=i<9?7:i%3===0?2:4
            box(x+i,yy,1,len+1,umber)
            box(x+i,yy,1,len-1,i<6?red:'#9c302a')
            box(x+i,yy,1,1,i<8?scarlet:plank)
            if(i<7)box(x+i,yy+3,1,1,gold)
        }
    }
    if(kind==='arch'){
        // Arche ouverte. Le ciel de la voûte laisse apparaître le sable.
        oval(28,33,25,4,shadow)
        stone(2,27,15,7)
        pillar(16,34,4)
        pillar(40,33,4)
        for(let i=0;i<7;i++){
            const a=i*Math.PI/7,b=(i+1)*Math.PI/7
            const pt=(angle:number,r:number):Point=>[28+round(r*Math.cos(angle)),18-round(r*Math.sin(angle))]
            face(umber,pt(a,9),pt(a,16),pt(b,16),pt(b,9))
            face(i<3?'#d88041':sand,pt(a+.04,11),pt(a+.04,15),pt(b-.04,15),pt(b-.04,11))
            line(...pt(a,16),...pt(b,16),i<3?honey:ivory)
        }
        stone(24,1,9,10)
        oval(28,6,3,3,umber);oval(28,5,2,2,teal);box(27,4,2,1,mint)
        pennant(4,8)
        stone(39,29,11,6)
        for(const [x,y] of [[4,35],[11,33],[33,35],[45,34],[49,31]]){
            box(x,y,5,2,clay);box(x,y,3,1,gold)
        }
    }
    if(kind==='column'){
        oval(11,30,10,3,shadow)
        pillar(9,30,4)
        stone(3,6,7,5)
        stone(11,26,10,6)
        box(1,30,14,2,'#d9884b');box(6,30,6,1,gold)
    }
    if(kind==='frieze'){
        for(let j=0;j<3;j++)for(let i=0;i<5;i++){
            if(j===0 && (i===1 || i===2))continue
            stone(i*10+(j%2)*4,j*5-2,11,6)
        }
        for(const x of [3,39]){stone(x,0,9,15);box(x+2,2,4,9,teal);line(x+3,3,x+3,7,mint)}
        for(let i=0;i<w;i++){
            const y=12+round(2*Math.cos(i*.18))
            box(i,y,1,3,'#bd713f');box(i,y,1,1,honey)
        }
    }
    if(kind==='sphinx'){
        // Colosse à demi enfoui, coiffe rayée et scarabée de turquoise.
        oval(24,31,23,5,shadow)
        face(umber,[2,31],[8,9],[17,3],[32,2],[41,11],[46,31])
        face('#c77a46',[4,29],[10,10],[18,4],[32,3],[40,12],[44,29])
        for(let i=0;i<6;i++) {
            const y=11+3*i
            line(10-i,y,37+i,y-1,i%2?teal:'#efa659',2)
            line(10-i,y,15-i,y,i%2?mint:gold)
        }
        face(umber,[12,10],[33,9],[33,23],[26,31],[17,30],[12,24])
        face(sand,[13,11],[29,10],[29,23],[25,29],[17,28],[13,22])
        face('#ce753b',[26,11],[32,10],[31,22],[26,27])
        stone(10,6,26,6)
        oval(21,8,4,4,umber);oval(21,7,3,3,teal);box(20,5,2,3,mint)
        for(const x of [14,23]){
            line(x,14,x+5,15,umber);box(x,16,6,2,ink);box(x+1,18,4,1,ivory)
        }
        face(clay,[21,16],[23,22],[18,22]);line(20,17,19,21,ivory)
        box(18,24,7,1,umber);box(19,25,5,1,ivory)
        line(32,7,28,12,umber);line(28,12,32,14,umber)
        for(let x=0;x<47;x++){
            const y=29+round(2*Math.sin(x*.17))
            box(x,y,1,4,'#d78546');box(x,y,1,1,gold)
        }
        stone(34,27,11,7);stone(1,29,8,6)
    }
    if(kind==='ribs'){
        oval(14,13,14,3,shadow)
        line(7,11,27,5,umber,3);line(7,10,27,4,'#fde0a3',2)
        for(let i=0;i<5;i++){
            const x=12+i*3,y=7-i
            line(x,y,x+2,y+4,umber,2);line(x+2,y+4,x+1,y+8,umber,2)
            line(x,y,x+2,y+4,ivory);line(x+2,y+4,x+1,y+8,sand)
        }
        oval(7,10,5,4,umber);oval(7,9,4,3,'#f9d496')
        for(const x of [5,8])box(x,9,2,2,umber)
        line(4,7,1,3,ivory);line(10,7,12,2,ivory);box(4,12,4,2,ivory)
    }
    function cask(x:number,y:number) {
        box(x-4,y-8,9,8,ink);box(x-3,y-9,7,10,ink)
        box(x-3,y-7,7,7,oak);box(x-2,y-7,3,7,plank)
        for(const v of [y-6,y-2]){box(x-3,v,7,1,slate);box(x-2,v,2,1,steel)}
        oval(x,y-8,3,1,honey);box(x-1,y-8,4,1,oak)
    }
    function wheel(x:number,y:number){
        oval(x,y,5,5,ink);oval(x,y,4,4,plank);oval(x,y,3,3,oak)
        for(const s of [-1,1])line(x-3,y-3*s,x+3,y+3*s,honey)
        box(x-1,y-1,3,3,ink);box(x,y,1,1,gold)
    }
    if(kind==='supplies'){
        oval(14,15,12,2,shadow)
        box(7,3,13,12,ink);box(8,4,11,10,oak)
        for(const s of [-1,1])line(13-5*s,4,13+5*s,13,honey)
        cask(5,16);cask(21,15)
    }
    if(kind==='cart'){
        oval(16,19,14,3,shadow)
        line(1,16,24,13,ink,2);line(1,15,24,12,honey)
        face(ink,[7,6],[27,4],[25,15],[9,17])
        for(let i=0;i<3;i++)line(9+i,7+i*3,25,5+i*3,i===0?honey:plank,2)
        for(const x of [11,23])line(x,7,x+1,14,oak,2)
        for(const [x,y] of [[11,5],[16,5],[22,4],[18,3]]){
            oval(x,y,3,2,umber);oval(x,y-1,2,1,scarlet);box(x,y-2,1,1,gold)
        }
        wheel(20,16)
    }
    if(kind==='camp'){
        oval(23,33,23,4,shadow)
        line(4,33,17,6,honey);line(44,30,17,7,ink)
        face(ink,[2,34],[16,6],[30,4],[45,31],[29,36])
        face('#9f342c',[5,33],[16,8],[29,34])
        face('#732b35',[17,8],[29,6],[43,30],[30,34])
        for(const x of [17,22,28])line(x,8,x+13,32-(x-17)*.25,plank)
        face(ink,[11,33],[16,17],[23,34]);line(15,14,8,32,honey,2)
        line(16,11,25,34,scarlet,2);line(4,32,16,8,gold)
        line(16,7,29,5,honey);line(17,7,17,1,ink,2)
        face(red,[18,1],[27,3],[18,5])
        cask(37,34)
    }
    if(kind==='fire'){
        oval(11,20,10,3,shadow)
        for(let i=0;i<10;i++){
            const x=11+8*Math.cos(i*.63), y=19+3*Math.sin(i*.63)
            box(x-1,y-1,3,3,ink);box(x-1,y-1,2,1,'#c28b61')
        }
        for(const s of [-1,1])line(6,18-s*2,15,18+s*2,oak,2)
        for(let i=-4;i<=4;i++){
            const a=round(11-Math.abs(i)*2+2*Math.sin(t*3+i*8))
            box(11+i,18-a,1,a+1,scarlet)
            box(11+i,19-a*.68,1,a*.64,gold)
        }
        glow(11,16,8+round(Math.sin(t*3)))
        for(let i=0;i<3;i++){
            const u=(frame+5*i)%16
            box(10+3*Math.sin(u+i),16-u,1,1,ivory)
        }
    }
    if(kind==='fence'){
        for(const y of [8,12]){box(0,y,37,2,ink);box(0,y,37,1,honey)}
        for(let x=2;x<36;x+=8){
            box(x,4,4,12,oak);box(x,4,2,10,plank);box(x-1,3,6,2,honey)
            oval(x+2,14,3,1,'#546032')
            box(x+3,12,2,2,x%3?scarlet:gold)
        }
    }
    if(kind==='beacon'){
        oval(7,22,7,2,shadow)
        box(4,19,7,4,night);box(6,7,3,14,ink);box(6,8,1,12,honey)
        box(3,6,9,8,ink);box(4,7,7,5,scarlet)
        face(night,[1,6],[7,1],[13,6]);line(2,5,7,1,frost)
        glow(7,9,6+round(Math.sin(2*t)))
        box(3,13,9,1,honey)
    }
    if(kind==='logs'){
        oval(15,14,14,2,shadow)
        for(const [x,y] of [[5,12],[12,13],[9,7]]){
            line(x,y-3,x+12,y-7,ink,6);line(x,y-2,x+12,y-6,oak,4)
            line(x,y-2,x+12,y-6,plank)
            oval(x,y,3,3,ink);oval(x,y,2,2,honey);box(x,y,1,1,oak)
        }
    }
    if(kind==='lodge'||kind==='chalet'){
        const ice=kind==='chalet'
        const roof=ice?slate:'#792537', tile=ice?steel:'#bf4731'
        oval(22,34,21,4,shadow)
        box(27,9,6,13,ink);box(28,9,3,9,plank);box(26,8,8,2,ice?snow:honey)
        smoke(30,8)
        face(ink,[5,34],[5,21],[14,9],[39,18],[39,32],[25,37])
        face(oak,[6,33],[6,22],[14,11],[24,23],[24,35])
        face(ice?'#514556':'#8d5035',[26,22],[38,20],[38,31],[26,34])
        for(let i=0;i<4;i++){
            line(7,23+i*3,23,25+i*3,plank)
            line(26,25+i*2,37,22+i*2,ink)
        }
        face(ink,[13,9],[30,8],[42,20],[24,24])
        face(roof,[15,10],[30,9],[40,19],[25,22])
        for(let i=0;i<5;i++){
            const x=16+i*2,y=11+i*2
            line(x,y,x+14,y-2,tile,2)
            line(x+3+i%2*4,y,x+5+i%2*4,y,ice?frost:scarlet)
        }
        if(ice)face(snow,[15,10],[30,8],[38,16],[22,18])
        for(const s of [-1,1]){
            line(13,9,13+s*11,22,ink,3)
            line(13,8,13+s*11,21,ice?snow:honey,2)
        }
        line(25,22,40,19,ice?snow:honey,2)
        for(const x of [6,21,25,37])box(x,23,2,10,ink)
        box(11,24,7,11,ink);box(12,25,5,9,plank);box(13,26,3,7,oak);box(15,30,1,1,gold)
        for(const [x,y] of [[14,19],[31,27]]){
            box(x-3,y-3,7,7,night);box(x-2,y-2,5,5,scarlet)
            glow(x,y,5+round(Math.sin(t*2)))
            line(x,y-2,x,y+2,oak)
        }
        if(ice){
            line(7,34,24,36,snow,2)
            for(const x of [26,30,34,36])box(x,21,1,x%3+2,frost)
        }else{
            cask(40,34);cask(45,36)
            box(2,29,7,5,ink);box(3,30,5,3,honey)
        }
    }
    if(kind==='mill'){
        oval(24,47,19,3,shadow)
        face(ink,[8,46],[13,21],[30,19],[36,45],[26,49])
        face('#f2cc91',[10,45],[14,22],[24,21],[26,47])
        face('#ab7152',[25,20],[30,22],[34,44],[27,47])
        for(const x of [12,22,29])line(x,25,x+1,43,oak)
        box(14,37,7,10,ink);box(15,38,5,8,oak);box(16,38,1,8,plank)
        for(const y of [33,36])line(7,y,26,y+2,ink,2)
        line(8,32,26,34,honey);line(27,34,35,31,oak,2)
        face(ink,[6,24],[20,5],[34,23])
        face(red,[9,23],[20,7],[27,23]);line(10,22,20,9,scarlet,2)
        box(20,2,2,7,honey)
        for(let i=0;i<4;i++){
            const a=(i+frame/SCENERY_FRAMES)*Math.PI/2
            for(let d=0;d<=19;d++)for(let j=-1;j<=(d<6?0:4);j++){
                const x=21+d*Math.cos(a)-j*Math.sin(a),y=23+d*Math.sin(a)+j*Math.cos(a)
                box(x,y,2,2,j<0?ink:j===0||d%5===0?oak:j===4?honey:ivory)
            }
        }
        oval(21,23,3,3,ink);oval(21,22,2,2,honey);box(20,21,2,2,ivory)
    }
    if(kind==='well'||kind==='wellIce'){
        oval(13,26,13,3,shadow)
        box(4,19,19,8,ink);oval(13,25,9,3,slate)
        for(let i=0;i<4;i++)box(5+i*4,20,3,6,i<2?'#bfa788':steel)
        oval(13,19,10,3,'#e1c192');oval(13,19,7,2,night);box(8,19,7,1,teal)
        for(const x of [5,20])box(x,9,3,11,oak)
        box(6,12,15,2,honey);box(13,13,1,7,plank)
        face(ink,[0,11],[12,1],[26,11]);face(red,[3,10],[12,3],[22,10])
        line(2,10,13,1,honey);box(2,11,22,1,honey)
        if(kind==='wellIce'){
            face(frost,[2,10],[12,2],[24,10]);face(snow,[2,10],[12,2],[19,8])
            line(5,19,10,20,snow);box(21,10,1,6,frost)
        }
    }
    if(kind==='boat'){
        const y=12+round(Math.sin(t))
        for(let i=0;i<4;i++)box(4+i*5+Math.cos(i+t)*2,16+i%2*2,5,1,'#91d5cb')
        face('#153c53',[1,y-1],[25,y-4],[20,y+3],[7,y+5])
        face(plank,[2,y-2],[24,y-5],[20,y+1],[7,y+3])
        line(3,y-2,23,y-5,honey)
        line(12,y-2,12,y-11,ink)
        face(ivory,[13,y-10],[14,y-3],[21,y-5]);line(14,y-8,18,y-5,scarlet)
        line(7,y-3,14,y+5,oak)
    }
    if(kind==='statue'){
        // Gardien de pierre, casque ailé et épée fichée dans la neige.
        oval(19,45,18,3,shadow)
        for(let i=0;i<3;i++){
            const x=3+i*3,y=42-i*4
            box(x,y,38-2*x,5,night);box(x+1,y+1,36-2*x,3,slate)
            box(x+1,y,29-2*x,2,i===0?snow:frost)
        }
        face(night,[6,34],[9,17],[19,12],[29,17],[32,35])
        face(slate,[9,32],[11,19],[27,19],[30,33])
        for(const s of [-1,1]){
            const x=19+s*10
            oval(x,19,6,5,night);oval(x,18,5,4,steel);oval(x-1,16,5,2,snow)
            line(x-1,22,18,26,night,5);line(x-1,22,18,26,steel,3)
            line(x,5,19+6*s,13,slate,3);line(x,4,19+6*s,9,frost,2)
        }
        oval(19,12,7,9,night);oval(19,10,6,7,steel)
        oval(18,6,6,3,snow);box(13,11,13,3,night)
        box(18,10,2,7,frost);box(14,12,3,1,mint);box(21,12,3,1,mint)
        box(17,21,5,17,night);box(18,22,3,15,steel);box(18,24,1,13,snow)
        box(12,24,15,3,night);box(13,24,13,1,honey);box(18,24,3,3,mint)
        box(8,41,20,1,steel)
        for(let i=0;i<3;i++)box(12+5*i,39,2,3,teal)
    }
    function shard(x:number,y:number,n:number){
        face('#303b67',[x-4,y],[x-3,y-n+5],[x,y-n],[x+4,y-n+6],[x+3,y])
        face('#5081ba',[x-3,y-1],[x-2,y-n+5],[x,y-n+2],[x+3,y-1])
        face('#74e6eb',[x-2,y-2],[x,y-n+1],[x+1,y-n+4],[x,y-2])
        line(x-2,y-n+5,x,y-n+1,snow)
    }
    if(kind==='crystal'){
        oval(12,18,12,3,steel)
        shard(13,18,17);shard(6,19,11);shard(19,19,13)
        oval(12,20,10,1,snow)
    }
    if(kind==='shrine'){
        oval(28,27,27,10,slate);oval(28,26,26,9,frost)
        oval(28,26,22,8,steel);oval(28,26,19,6,night)
        for(let i=0;i<18;i++){
            const a=i*Math.PI/9
            box(27+20*Math.cos(a),25+7*Math.sin(a),2,2,i%5===frame%5?snow:mint)
        }
        for(const [x,y] of [[6,24],[15,17],[39,17],[49,25],[11,33],[43,33]]){
            box(x-3,y-13,7,14,night);box(x-2,y-12,4,12,slate)
            box(x-2,y-8,1,6,teal);line(x-1,y-7,x+1,y-9,mint)
            oval(x,y-13,4,2,snow)
        }
        const lift=round(Math.sin(t)*2)
        oval(28,26,7,2,teal)
        glow(28,15+lift,10,'#55e4f2')
        shard(28,21+lift,16)
        for(let i=0;i<5;i++){
            const a=i*1.25+t
            box(27+10*Math.cos(a),15+lift+4*Math.sin(a),2,2,snow)
        }
    }
    if(kind==='ducks'){
        for(let i=0;i<3;i++){
            const x=40-i*14+round(Math.sin(t-i*.6)*4), y=9+i*4+round(Math.sin(t*2+i))
            const r=i===0?5:3
            line(x-r-5,y+2,x+2,y+2,'#62b1c2')
            box(x-8+Math.cos(t+i)*3,y+3,4,1,'#c7e7d8')
            oval(x,y,r,2,i===0?snow:gold)
            oval(x+r-1,y-3,i===0?3:2,2,i===0?teal:honey)
            box(x+r,y-4,1,1,night);box(x+r+2,y-2,2,1,scarlet)
            line(x-3,y-1,x,y,frost)
        }
    }
    if(kind==='sheep'||kind==='hen'){
        const peck=round(Math.max(0,Math.sin(t*2))*4)
        oval(10,13,9,1,shadow)
        if(kind==='hen'){
            for(const x of [8,12])box(x,9,1,4,honey)
            face(umber,[2,3],[8,6],[9,10],[4,9]);oval(10,8,5,3,honey)
            oval(10,7,4,2,ivory);box(12,4+peck,5,4,snow)
            box(13,2+peck,3,2,red);box(15,5+peck,1,1,night);box(17,6+peck,2,1,gold)
        }else{
            for(const x of [5,8,11,14])box(x,9,2,5,night)
            oval(9,8,8,5,'#8e786c')
            for(const [x,y] of [[5,7],[9,5],[13,6],[9,8]])oval(x,y,4,3,snow)
            oval(16,6+peck,3,3,night)
            box(12,4+peck,8,1,ink);box(16,5+peck,1,1,ivory);box(14,3+peck,4,1,frost)
        }
    }
    if(kind==='stall'||kind==='shed'||kind==='snowShed'){
        const market=kind==='stall'
        oval(17,26,16,2,shadow)
        box(4,10,26,16,ink);box(6,11,22,14,oak)
        for(let i=0;i<6;i++)box(7+i*4,11,2,13,plank)
        for(let i=0;i<7;i++){
            const x=5+i*4
            line(x,3,x-3,11,market?(i%2?ivory:red):oak,4)
            box(x-3,12,4,3,market?(i%2?honey:umber):ink)
            box(x-3,10,4,1,market?gold:plank)
        }
        line(4,2,33,2,ink);line(6,3,32,3,honey)
        if(market){
            box(7,15,20,6,ink);box(2,20,30,6,oak);box(2,20,30,2,honey)
            for(let i=0;i<8;i++){
                oval(6+i*3,19-i%2,2,1,[scarlet,gold,'#a8c34c'][i%3]);box(6+i*3,17-i%2,1,1,ivory)
            }
            cask(33,28)
        }else{
            box(13,15,11,11,ink);box(14,16,9,9,oak)
            for(const i of [-1,1])line(18+i*4,16,18-i*4,24,honey)
            cask(6,27)
            if(kind==='snowShed'){
                face(frost,[5,3],[32,3],[29,13],[2,13])
                face(snow,[5,2],[32,2],[27,8],[3,12])
                for(const x of [6,12,22,25])box(x,13,1,x%4+1,frost)
                box(4,26,10,1,snow)
            }
        }
    }
    if(kind==='garland'){
        for(const x of [1,54]){box(x,1,2,24,ink);box(x,1,1,22,plank);box(x-1,0,4,2,gold)}
        for(let x=2;x<55;x++){
            const y=round(2+7*Math.sin((x-2)*Math.PI/52))
            box(x,y,1,1,ink)
            const a=x%10
            if(a>0)box(x+round(Math.sin(t+x*.05)),y+1,1,7-Math.abs(5-a),[scarlet,ivory,teal][Math.floor(x/10)%3])
        }
    }
    if(kind==='hay'){
        oval(12,16,11,2,shadow)
        for(const [x,y] of [[10,6],[6,13],[17,13]]){
            oval(x,y,6,5,umber);oval(x-1,y,5,4,honey);oval(x-1,y,3,2,plank)
            box(x-1,y,2,1,ivory);box(x-3,y-4,5,1,gold)
        }
    }
    if(kind==='fir'){
        oval(11,32,11,2,shadow);box(10,21,3,12,oak)
        for(let i=0;i<4;i++){
            const y=28-i*5,r=11-i*2
            face(night,[11,y-r-5],[11-r,y],[11,y+2],[11+r,y])
            face('#305264',[11,y-r-4],[12-r,y-1],[10,y])
            face(frost,[11,y-r-6],[12-r,y-4],[12,y-2],[10+r,y-4])
            face(snow,[11,y-r-6],[11-r,y-4],[11,y-6])
        }
    }
    if(kind==='snowman'){
        oval(9,22,8,2,steel);oval(9,17,7,6,frost);oval(8,16,5,5,snow)
        oval(9,9,5,5,snow);box(6,8,1,1,night);box(10,8,1,1,night)
        line(8,10,4,11,scarlet);box(4,13,11,2,red);box(12,14,2,4,red)
        box(3,4,12,2,night);box(6,0,7,5,ink);box(7,1,1,3,slate)
        for(const y of [16,19])box(8,y,1,1,ink)
    }
    if(kind==='sled'){
        oval(16,14,15,1,shadow)
        for(const y of [10,14]){
            line(3,y-3,6,y,ink);line(6,y,29,y,ink);line(5,y-1,28,y-1,honey)
        }
        for(const x of [9,24])box(x,7,2,6,oak)
        box(5,6,25,4,umber);box(5,6,25,1,scarlet)
        box(12,2,11,4,plank);box(18,1,2,6,gold)
    }
    if(kind==='blossom'){
        for(let i=0;i<14;i++){
            const x=3+(i*11)%34,y=8+(i*7)%11
            oval(x,y,3,3,'#31513c');box(x,y-2,2,2,'#91ba49')
            if(i%3)oval(x,y-3,2,1,i%2?'#ff9ea9':ivory)
        }
        for(let i=0;i<2;i++){
            const x=11+i*18+round(Math.cos(t+i)*6),y=5+round(Math.sin(t*2+i)*3)
            const r=1+round(Math.sin(t*4)+1)
            box(x-r,y,r*2+1,2,i?gold:snow);box(x,y,1,3,ink)
        }
    }
    if(kind==='marker'){
        box(9,4,3,21,ink);box(9,5,1,18,honey);oval(10,24,8,1,shadow)
        for(const [s,y] of [[1,5],[-1,12]]){
            box(3,y,14,6,ink);box(4,y+1,12,4,plank)
            for(let i=-2;i<=2;i++)box(9+s*(9-Math.abs(i)),y+3+i,2,1,oak)
            line(6,y+2,12,y+2,honey)
        }
    }
    if(kind==='banner')pennant(1,3)
    if(kind==='rack'){
        oval(14,20,14,2,shadow)
        for(const x of [3,22])line(x,7,x+2,21,ink,2)
        for(let i=0;i<3;i++){
            const x=7+i*6
            line(x,2,x+2,19,honey);face(steel,[x,0],[x-2,6],[x+2,5]);box(x,1,1,3,snow)
        }
        for(const y of [10,16]){box(1,y,25,3,ink);box(2,y,23,1,plank)}
        oval(22,16,6,6,ink);oval(22,16,5,5,gold);oval(22,16,4,4,red);oval(22,16,2,2,steel)
    }
    if(kind==='pots'){
        oval(11,13,11,1,shadow)
        for(const [x,y] of [[6,6],[16,8]]){
            oval(x,y+1,5,6,umber);oval(x-1,y+1,4,5,plank)
            box(x-3,y-5,6,3,clay);box(x-4,y-6,8,2,gold);box(x-3,y-6,6,1,umber)
            box(x-5,y,9,2,teal);box(x-4,y-2,1,4,ivory)
        }
    }
    if(kind==='obelisk'){
        oval(10,44,10,3,shadow);stone(1,38,18,6);stone(3,34,14,5)
        face(umber,[10,0],[15,9],[17,35],[3,35],[5,9])
        face(sand,[6,9],[11,8],[11,34],[4,34]);face(clay,[12,8],[14,9],[16,34],[12,34])
        face(gold,[10,1],[5,9],[11,8]);line(6,10,4,34,ivory)
        for(const y of [13,20,27]){box(7,y,4,2,teal);box(8,y+1,1,4,umber);box(9,y+3,1,1,teal)}
    }
    if(kind==='brazier'){
        oval(8,23,7,1,shadow);box(5,13,6,10,ink);box(6,14,2,8,plank)
        box(2,21,12,2,ink);box(3,21,10,1,honey)
        face(ink,[1,10],[14,10],[11,16],[4,16]);box(2,11,12,1,gold)
        glow(8,8,6+round(Math.sin(t*3)))
        for(let x=-4;x<=4;x++){
            const a=round(6-Math.abs(x)+2*Math.sin(t*3+x))
            box(8+x,11-a,1,a,scarlet);box(8+x,11-a*.7,1,a*.7,gold)
        }
        box(7,7,2,4,ivory)
    }
    ctx.restore()
}
