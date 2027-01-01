// Dessins originaux War Seasons. Relancer avec node scripts/bestiaire.mjs.
// Vue de trois quarts à droite. Les pieds sont à au bas de la pose, avant retournement.
// Les articulations et le point d'émission des sorts sont calculés ensemble.
import { troop } from './troupes.mjs'
import { knight } from './chevalier.mjs'
import { mkdirSync, writeFileSync } from 'node:fs'
import { sheet } from './pixel.mjs'
import { bosses } from './boss.mjs'
const output = new URL('../frontend-web/public/bestiary/',import.meta.url)
mkdirSync(output,{recursive:true})
const meta={types:{BOSS_WARLORD:bosses(output)}}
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
