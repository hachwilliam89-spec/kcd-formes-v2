// Empreinte des frappes du web (strikes.ts, boss.ts), lue par client-godot/tests/Attaques.gd.
// Après un changement voulu côté web : node scripts/visual-export/releve-frappes.mjs --ecrire
import { readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { strike } from '../../frontend-web/components/game/strikes.ts'
import { bossStrike } from '../../frontend-web/components/game/boss.ts'

const jeu = new URL('../../frontend-web/components/game/', import.meta.url)
export const reference = new URL('../../client-godot/tests/frappes-web.json', import.meta.url)
const { types } = JSON.parse(readFileSync(new URL('bestiary.json', jeu), 'utf8'))

const TROUPES = ['GOBLIN', 'ORC', 'SAPEUR', 'TROLL', 'CHARIOT']
const POSES_TROUPE = [2, 4, 5, 6.4, 7, 8.25, 10.5]
const POSES_GARDIEN = [2, 4, 5.5, 6.3, 7, 8.7, 10]
const PRES = [100, 103.3]
const LOIN = [190, 120]
const ANGLE_GUEULE = 0.3

// Nombre de pixels couverts et bornes : une forme absente, réduite ou déplacée change l'empreinte.
function relever(tracer) {
    const pixels = new Set()
    tracer((x, y, _couleur, cote) => {
        const gauche = Math.round(x - cote / 2)
        const haut = Math.round(y - cote / 2)
        for (let u = gauche; u < Math.round(gauche + cote); u++) {
            for (let v = haut; v < Math.round(haut + cote); v++) pixels.add(`${u},${v}`)
        }
    })
    const points = [...pixels].map((cle) => cle.split(',').map(Number))
    if (!points.length) return [0, 0, 0, 0, 0]
    const colonnes = points.map(([u]) => u)
    const lignes = points.map(([, v]) => v)
    return [points.length, Math.min(...colonnes), Math.min(...lignes), Math.max(...colonnes), Math.max(...lignes)]
}

export function empreintes() {
    const cas = []
    for (const type of TROUPES) {
        const echelle = types[type].display / types[type].size
        for (let arme = 0; arme < 4; arme++) for (const pose of POSES_TROUPE) {
            const gauche = arme % 2 === 1
            const [depart, cible] = gauche ? [LOIN, PRES] : [PRES, LOIN]
            cas.push({ type, arme, pose, gauche, depart, cible, echelle,
                trace: relever((dessin) => strike(type, arme, pose, ...depart, ...cible, echelle, gauche, dessin)) })
        }
    }
    for (let arme = 0; arme < 4; arme++) for (const pose of POSES_GARDIEN) {
        cas.push({ type: 'BOSS_WARLORD', arme, pose, angle: ANGLE_GUEULE, depart: PRES, cible: LOIN,
            trace: relever((dessin) => bossStrike(arme, pose, ...PRES, ...LOIN, dessin, ANGLE_GUEULE)) })
    }
    return cas
}

if (process.argv[1] === fileURLToPath(import.meta.url) && process.argv.includes('--ecrire')) {
    writeFileSync(reference, '[\n' + empreintes().map((cas) => JSON.stringify(cas)).join(',\n') + '\n]\n')
}
