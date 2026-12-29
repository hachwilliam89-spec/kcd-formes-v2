// Silhouette en contre-jour. Le poignet entraîne le bord de l'aile,
// puis les rémiges et le bout de la queue suivent avec un léger retard.
const { sin, cos, round, PI } = Math
const ink = '#16142c', shadow = '#31203c', scale = '#51405b'
const copper = '#ba604d', gold = '#ffb064', membrane = '#78344a'
type Point = [number, number]

export function createDragon() {
    const canvas = document.createElement('canvas')
    canvas.width = 164
    canvas.height = 134
    const g = canvas.getContext('2d')!
    g.translate(94,68)

    // Remplissage par lignes pour garder le bord des ailes net au grossissement.
    function polygon(color:string, ...points: Point[]) {
        const rows = new Map<number, number[]>()
        points.forEach(([x,y],i) => {
            const [u,v] = points[(i+1)%points.length]
            const low = round(Math.min(y,v)), high = round(Math.max(y,v))
            for (let j=low;j<high;j++) {
                const cuts = rows.get(j) ?? []
                cuts.push(round(x+(j-y)*(u-x)/(v-y)))
                rows.set(j,cuts)
            }
        })
        g.fillStyle = color
        for (const [y,cuts] of rows) {
            cuts.sort((a,b)=>a-b)
            for(let j=0;j+1<cuts.length;j+=2)g.fillRect(cuts[j],y,cuts[j+1]-cuts[j]+1,1)
        }
    }
    function stroke(color:string, r:number, ...points:Point[]) {
        g.fillStyle=color
        for(let i=1;i<points.length;i++){
            const [x,y]=points[i-1], [u,v]=points[i]
            const steps=Math.ceil(Math.hypot(u-x,v-y)) || 1
            for(let j=0;j<=steps;j++)g.fillRect(round(x+(u-x)*j/steps),round(y+(v-y)*j/steps),r,r)
        }
    }
    function wing(phase:number, far:boolean) {
        const side=far ? 1 : -1
        const reach=far ? .78 : 1
        const root:Point=[4,-2]
        const elbow:Point=[4+side*13, -9-12*cos(phase)]
        const wrist:Point=[8+side*17, -10-28*cos(phase-.43)*reach]
        const [u,v]=wrist
        const fan:Point[]=[]
        for(let j=0;j<5;j++){
            const k=j/4
            const tip:Point=[u+side*(42-18*k)-k*20,v+(-19+44*k)*cos(phase-.8)*reach+10*k]
            if(j>0){
                const last=fan[fan.length-1]
                const notch:Point=[(tip[0]+last[0]+u)*.333,(tip[1]+last[1]+v)*.333]
                polygon(ink,wrist,last,notch,tip)
                polygon(far?shadow:membrane,wrist,[last[0]-side*5,last[1]],notch,[tip[0]-side*6,tip[1]])
                stroke(far?shadow:copper,1,wrist,tip)
                stroke(ink,1,[u,v+1],[tip[0],tip[1]+1])
            }
            fan.push(tip)
        }
        polygon(ink,root,elbow,wrist,fan[4],[-14,4])
        polygon(far?shadow:membrane,elbow,wrist,[fan[4][0]-side*5,fan[4][1]],[-10,1])
        stroke(ink,4,root,elbow,wrist)
        stroke(ink,2,wrist,fan[0])
        stroke(scale,2,root,elbow,wrist)
        stroke(far?copper:gold,1,elbow,wrist,fan[0])
        polygon(ink,[u-2,v],[u+2,v],[u+4,v-7])
    }
    return function draw(ctx:CanvasRenderingContext2D,t:number) {
        const f=((t-4.1)%24)/7.6
        if(f<0 || f>=1)return
        // Une traversée toutes les 24 s, avec une accélération au passage proche.
        const x=-230+2120*f-90*sin(f*2*PI)
        const y=260+214*sin(f*PI)+43*sin(2*f*PI)
        const size=1.1+1.24*sin(f*PI)**3
        const phase=f*PI*16+1.38*sin(f*PI*10)
        g.clearRect(-94,-68,164,134)
        wing(phase+.15,true)
        let tip:Point=[-10,0]
        for(let i=0;i<69;i++){
            const k=i/68,r=round(6*(1-k)**1.5)
            const a=-11-i,b=round(3+8*k+11*k*sin(phase*.42-k*6))
            g.fillStyle=ink
            g.fillRect(a,b-r,2,r*2+2)
            g.fillStyle=i%6===0?copper:scale
            g.fillRect(a,b-r,1,1)
            if(i%7===0)polygon(ink,[a,b-r],[a-4,b-r-4],[a-3,b-r+2])
            tip=[a,b]
        }
        polygon(ink,tip,[tip[0]-6,tip[1]-4],[tip[0]-13,tip[1]+2],[tip[0]-5,tip[1]+3])
        for(const x of [-12,11]){
            stroke(ink,3,[x,4],[x-3,12],[x-9,11],[x-12,15])
            stroke(ink,1,[x-9,11],[x-8,16])
        }
        polygon(ink,[-26,3],[-7,-9],[15,-7],[30,-15],[41,-12],[24,-1],[9,9],[-8,10])
        stroke(scale,3,[-17,0],[4,-5],[16,-5],[33,-15])
        stroke(copper,1,[-12,8],[6,9],[17,4],[31,-8])
        for(let j=0;j<7;j++){
            const x=12+j*4,y=-6-j*1.6
            polygon(ink,[x,y+2],[x-6,y-7],[x+5,y])
            stroke(copper,1,[x-6,y-7],[x+4,y])
        }
        polygon(ink,[29,-11],[13,-24],[35,-18],[44,-16],[50,-11],[59,-10],[56,-5],[42,-6],[51,-2],[39,-3])
        stroke(gold,1,[18,-23],[35,-18],[43,-16],[49,-11],[56,-10])
        stroke(scale,2,[31,-14],[40,-14],[47,-10])
        stroke('#ffdb78',1,[42,-12],[45,-11])
        stroke(ink,1,[54,-6],[53,-3])
        wing(phase,false)
        ctx.save()
        ctx.translate(round(x),round(y+5*sin(phase-.65)))
        ctx.rotate(.23*cos(f*PI)+.09*cos(2*f*PI))
        ctx.imageSmoothingEnabled=false
        ctx.drawImage(canvas,-94*size,-68*size,164*size,134*size)
        ctx.restore()
    }
}
