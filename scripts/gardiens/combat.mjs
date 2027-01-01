// Attaque et mort des gardiens : douze images chacune, tirées des poses dessinées.
// Une pose tenue garde de l'élan : le corps penche, se tasse ou se redresse autour
// de ses appuis, qui ne bougent pas. Le coup part toujours à la sixième image.
import { COTE, deformer } from './image.mjs'

const SOL = 133
const CENTRE = 72
const TETE = 110

// Un geste : pose, inclinaison de la tête en pixels (négatif : en arrière), hauteur relative.
const ATTAQUE = [
    { pose: 0, penche: -1, hauteur: 0.99 },
    { pose: 0, penche: -4, hauteur: 0.96 },
    { pose: 1, penche: 2, hauteur: 0.97 },
    { pose: 1, penche: -2, hauteur: 1 },
    { pose: 1, penche: -5, hauteur: 1.02 },
    { pose: 2, penche: 5, hauteur: 0.96 },
    { pose: 2, penche: 3, hauteur: 0.93 },
    { pose: 2, penche: 1, hauteur: 0.97 },
    { pose: 2, penche: 0, hauteur: 1 },
    { pose: 3, penche: 3, hauteur: 0.97 },
    { pose: 3, penche: 1, hauteur: 0.99 },
    { pose: 3, penche: -1, hauteur: 1 },
]
// Il chancelle debout, tombe à genoux, puis s'écrase et se tasse. La dernière image tient.
const MORT = [
    { pose: 'debout', penche: -4, hauteur: 0.98 },
    { pose: 'debout', penche: 3, hauteur: 0.93 },
    { pose: 0, penche: -3, hauteur: 1.07 },
    { pose: 0, penche: 0, hauteur: 1 },
    { pose: 0, penche: 3, hauteur: 0.92 },
    { pose: 0, penche: 7, hauteur: 0.78 },
    { pose: 1, penche: 2, hauteur: 1.05 },
    { pose: 1, penche: 1, hauteur: 0.9 },
    { pose: 1, penche: 0, hauteur: 1.04 },
    { pose: 1, penche: 0, hauteur: 0.98 },
    { pose: 1, penche: 0, hauteur: 1.01 },
    { pose: 1, penche: 0, hauteur: 1 },
]
// Le cou et la tête du dragon sont dessinés par le jeu sur la sixième image :
// pendant le jet, seules l'aile et la queue bougent.
const AILE_DU_SOUFFLE = { 5: 0, 6: 3, 7: 1, 8: -3 }

// En vol, `aile` lève (positif) ou baisse la pointe des ailes et `chute` abaisse tout le corps.
const ATTAQUE_EN_VOL = [
    { pose: 0, aile: -3, chute: 1 }, { pose: 0, aile: 2, chute: 0 },
    { pose: 1, aile: -4, chute: 0 }, { pose: 1, aile: 0, chute: -2 }, { pose: 1, aile: 3, chute: -3 },
    { pose: 2, aile: 7, chute: 1 }, { pose: 2, aile: 0, chute: 3 }, { pose: 2, aile: -5, chute: 2 }, { pose: 2, aile: -7, chute: 1 },
    { pose: 3, aile: -2, chute: 1 }, { pose: 3, aile: 2, chute: 0 }, { pose: 3, aile: 5, chute: 0 },
]
// La Veilleuse se replie, tombe, puis ses plumes se dispersent.
const MORT_EN_VOL = [
    { pose: 'debout', aile: 6, chute: -2 }, { pose: 'debout', aile: -14, chute: 1 },
    { pose: 0, aile: 4, chute: 0 }, { pose: 0, aile: 0, chute: 3 }, { pose: 0, aile: -3, chute: 7 }, { pose: 0, aile: -6, chute: 10 },
    { pose: 1, chute: -22, largeur: 0.55 }, { pose: 1, chute: -16, largeur: 0.75 }, { pose: 1, chute: -10, largeur: 0.9 },
    { pose: 1, chute: -5, largeur: 1 }, { pose: 1, chute: -2, largeur: 1.06 }, { pose: 1, chute: 0, largeur: 1.1 },
]

const borner = valeur => Math.min(1, Math.max(0, valeur))
const doux = valeur => borner(valeur) ** 2 * (3 - 2 * borner(valeur))

/** Déplacement du point d'arrivée (x, y) pour un gardien qui a les pieds au sol. */
function gesteAuSol({ penche, hauteur }) {
    return (x, y) => {
        if (y >= SOL) return [0, 0]
        const source = (SOL - y) / hauteur
        return [penche * (source / TETE) ** 1.4, source - (SOL - y)]
    }
}

function gesteEnVol({ aile = 0, chute, largeur = 1 }, rang) {
    return (x, y) => {
        const ecart = Math.max(0, Math.abs(x - CENTRE - 8) - 16) / 45
        const tentacules = doux((y - 66) / 50)
        return [
            (x - CENTRE) * (1 - 1 / largeur) + 2.5 * Math.sin(rang * 0.9 - y / 15) * tentacules * (largeur === 1 ? 1 : 0),
            chute - aile * ecart * (1 - doux((y - 62) / 16)),
        ]
    }
}

/** Battement de l'aile et de la queue : tout ce qui est devant le cou reste fixe. */
const battement = hauteur => (x, y) => [0, -hauteur * doux((74 - x) / 50) * doux((94 - y) / 40)]

function gesteAttaque(nom, rang) {
    if (nom === 'veilleuse') return { pose: ATTAQUE_EN_VOL[rang].pose, glissement: gesteEnVol(ATTAQUE_EN_VOL[rang], rang) }
    if (nom === 'dragon' && rang in AILE_DU_SOUFFLE) return { pose: 2, glissement: battement(AILE_DU_SOUFFLE[rang]) }
    return { pose: ATTAQUE[rang].pose, glissement: gesteAuSol(ATTAQUE[rang]) }
}

export const attaque = (nom, poses) => ATTAQUE.map((_, rang) => {
    const { pose, glissement } = gesteAttaque(nom, rang)
    return deformer(poses[pose], glissement)
})

export function mort(nom, debout, poses) {
    const enVol = nom === 'veilleuse'
    return (enVol ? MORT_EN_VOL : MORT).map((geste, rang) => deformer(
        geste.pose === 'debout' ? debout : poses[geste.pose],
        enVol ? gesteEnVol(geste, rang) : gesteAuSol(geste),
    ))
}

/** Suit le poing, la gueule, le tranchant ou la lanterne d'une image à l'autre. */
export function pointsDeFrappe(nom, points) {
    return ATTAQUE.map((_, rang) => {
        const { pose, glissement } = gesteAttaque(nom, rang)
        const [x, y] = points[pose]
        // Le glissement se lit depuis l'arrivée : deux passes suffisent à le retrouver.
        let arrivee = [x, y]
        for (let passe = 0; passe < 3; passe++) {
            const [dx, dy] = glissement(...arrivee)
            arrivee = [x + dx, y + dy]
        }
        return arrivee.map(valeur => Math.min(COTE - 1, Math.max(0, Math.round(valeur))))
    })
}
