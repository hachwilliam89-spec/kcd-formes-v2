// Planches des quatre gardiens. Rangées : marche (deux), mort, attaque.
// Les poses dessinées à la main sont dans scripts/gardiens, dans l'ordre :
// trois de marche, deux de mort, quatre d'attaque. Toutes les images en sont déduites.
import { attaque, mort, pointsDeFrappe } from './gardiens/combat.mjs'
import { marche, IMAGES_MARCHE } from './gardiens/marche.mjs'
import { COTE, lirePoses } from './gardiens/image.mjs'
import { sheet } from './pixel.mjs'

export const GARDIENS = ['titan', 'dragon', 'sanglier', 'veilleuse']
const COLONNES = 12
const IMAGES_COMBAT = 12

// Poing, gueule, tranchant et lanterne au fil des quatre poses d'attaque.
const POINTS_DE_FRAPPE = [
    [[120,74],[118,32],[114,123],[117,112]],
    [[120,65],[113,49],[120,95],[128,93]],
    [[119,56],[96,28],[133,114],[127,88]],
    [[106,92],[110,94],[111,88],[110,93]],
]

export function bosses(dossier) {
    GARDIENS.forEach((nom, variante) => {
        const poses = lirePoses(new URL('./gardiens/' + nom + '.png', import.meta.url))
        const images = [
            ...marche(nom, poses),
            ...mort(nom, poses[1], poses.slice(3, 5)),
            ...attaque(nom, poses.slice(5)),
        ]
        const planche = sheet(COTE * COLONNES, COTE * images.length / COLONNES)
        images.forEach((image, rang) => {
            const x = rang % COLONNES * COTE, y = Math.floor(rang / COLONNES) * COTE
            for (let ligne = 0; ligne < COTE; ligne++) {
                image.copy(planche.pixels, 1 + (y + ligne) * planche.stride + x * 4, ligne * COTE * 4, (ligne + 1) * COTE * 4)
            }
        })
        planche.save(new URL('BOSS_WARLORD' + (variante ? '-' + variante : '') + '.png', dossier))
    })
    const origins = POINTS_DE_FRAPPE.map((points, variante) => pointsDeFrappe(GARDIENS[variante], points))
    return {
        size: COTE, walk: IMAGES_MARCHE, death: IMAGES_COMBAT, attack: IMAGES_COMBAT,
        display: 126, columns: COLONNES, foot: 134, walkFps: 16, attackFps: 17, origins,
    }
}
