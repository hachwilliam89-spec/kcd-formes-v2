// Marche des quatre gardiens : 24 images tirées d'une seule pose dessinée.
// Les membres sont découpés puis glissés ligne par ligne. Un pied posé recule
// toujours de la même distance, donc il ne patine pas quand l'image suit le sol.
import {
    COTE, assombrir, decouper, deformer, masque, nouvelleImage,
    retirerMiettes, rongerBords, superposer,
} from './image.mjs'

export const IMAGES_MARCHE = 24
const TOUR = 2 * Math.PI

const borner = (valeur, mini, maxi) => Math.min(maxi, Math.max(mini, valeur))
function doux(valeur) {
    const t = borner(valeur, 0, 1)
    return t * t * (3 - 2 * t)
}

// `appui` : part du cycle où un pied touche le sol. À quatre pattes, elle dépasse
// les trois quarts : un seul membre se lève à la fois.
// `amplitude` : demi-course du pied. `haut` et `cheville` : lignes où le membre
// commence à bouger et où il devient un pied rigide. `neutre` : décalage du pied au milieu du pas.
const PATTE_ARRIERE = {
    contour: [[52,97],[55,93],[59,91],[65,94],[68,100],[70,107],[68,112],[65,116],[64,120],[70,122],[78,128],[78,134],[54,134],[53,125],[49,121],[49,116],[54,112],[53,106]],
    haut: 96, cheville: 124, pied: 63, courbe: true,
}
const PATTE_AVANT = {
    contour: [[81,101],[86,97],[90,101],[91,108],[94,112],[98,120],[102,123],[108,129],[108,134],[90,134],[88,126],[84,122],[80,117],[74,111],[78,108],[80,104]],
    haut: 100, cheville: 124, pied: 97,
}
const JAMBE_SANGLIER = {
    contour: [[48,98],[54,97],[60,96],[66,95],[71,95],[72,99],[72,113],[69,114],[69,118],[66,121],[66,127],[72,129],[73,134],[46,134],[46,123],[49,118],[47,113],[47,104]],
    haut: 97, cheville: 126, pied: 58,
}
const JAMBE_TITAN = {
    contour: [[60,82],[80,84],[91,86],[94,95],[93,106],[86,112],[93,118],[94,124],[73,124],[73,116],[70,112],[68,103],[70,98],[60,97]],
    haut: 86, cheville: 113, pied: 80,
}

export const ARTICULATIONS = {
    titan: {
        appui: 0.76, amplitude: 15, levee: 7, balancement: 1.6,
        derriere: [
            { ...JAMBE_TITAN, phase: 0.5, neutre: -3 },
            {
                pose: 2, contour: [[94,84],[100,78],[112,74],[116,82],[125,91],[128,104],[130,112],[134,118],[133,132],[101,132],[101,121],[107,115],[105,108],[99,105],[93,98]],
                haut: 80, cheville: 112, pied: 116, genou: 2, phase: 0.75, neutre: -3,
            },
            { ...JAMBE_TITAN, phase: 0, decalage: -35, neutre: -8 },
        ],
        devant: [{
            contour: [[33,70],[40,66],[50,65],[60,69],[65,76],[66,84],[61,88],[61,98],[57,103],[64,107],[70,114],[75,122],[74,134],[40,134],[37,128],[34,120],[34,112],[35,106],[30,103],[28,109],[24,108],[20,88],[24,79],[36,78]],
            haut: 76, cheville: 112, pied: 56, genou: 1, phase: 0.25, neutre: 6,
        }],
        effacer: [
            [[96,85],[100,82],[113,80],[126,86],[131,100],[131,112],[125,123],[104,121],[97,111],[95,90]],
            [[14,128],[14,115],[20,111],[24,105],[30,102],[36,107],[36,128]],
        ],
        fond: { couleur: [48,34,44], contour: [[36,72],[62,74],[64,86],[56,96],[40,92]] },
    },
    dragon: {
        appui: 0.76, amplitude: 14, levee: 7, balancement: 0.8, ailes: true,
        derriere: [
            { ...PATTE_ARRIERE, phase: 0.5, decalage: -3, neutre: -7, lointain: true },
            { ...PATTE_AVANT, phase: 0.75, decalage: 6, neutre: -3, lointain: true },
        ],
        devant: [
            { ...PATTE_ARRIERE, phase: 0, neutre: -11 },
            { ...PATTE_AVANT, phase: 0.25, neutre: 1 },
        ],
        effacer: [
            [[97,112],[102,111],[104,109],[107,112],[110,122],[107,127],[103,126],[98,120]],
            [[84,127],[90,127],[90,134],[84,134]],
            [[23,116],[36,115],[38,122],[42,127],[42,134],[23,134]],
        ],
        fond: { couleur: [34,32,62], contour: [[50,94],[58,91],[68,95],[71,108],[91,110],[91,99],[80,100],[78,110],[54,113]] },
        parDessus: [[40,60],[110,60],[110,106],[91,110],[88,101],[80,99],[68,94],[58,91],[48,96]],
    },
    sanglier: {
        appui: 0.62, amplitude: 16, levee: 8, balancement: 1.6,
        derriere: [{ ...JAMBE_SANGLIER, phase: 0.5, decalage: 19, neutre: -9, lointain: true }],
        devant: [{ ...JAMBE_SANGLIER, phase: 0, neutre: 6 }],
        effacer: [[[85,99],[88,98],[99,97],[99,114],[90,120],[88,113],[86,104]]],
        fond: { couleur: [38,12,24], contour: [[46,97],[72,95],[72,112],[62,116],[48,112]] },
        parDessus: [[0,0],[143,0],[143,120],[100,120],[99,90],[84,92],[72,94],[48,101],[44,104],[0,104]],
    },
}

/** Position du pied dans le cycle : recul régulier au sol, puis retour en l'air. */
export function pas(cycle, { appui, amplitude }) {
    const t = cycle - Math.floor(cycle)
    if (t < appui) return { avance: amplitude * (1 - 2 * t / appui), levee: 0, pointe: 0 }
    const vol = (t - appui) / (1 - appui)
    return {
        avance: amplitude * (2 * doux(vol) - 1),
        levee: Math.sin(Math.PI * vol) ** 0.8,
        pointe: Math.sin(TOUR * vol),
    }
}

function bougerMembre(membre, cycle, rig, corps) {
    const { avance, levee, pointe } = pas(cycle + membre.phase, rig)
    const { haut, cheville, neutre, pied, genou = 3, decalage = 0 } = membre
    const hauteur = levee * rig.levee
    const bas = cheville - hauteur
    return deformer(membre.image, (x, y) => {
        const part = borner((y - haut) / (bas - haut), 0, 1)
        const poids = membre.courbe ? part * part * (1.6 - 0.6 * part) : part
        const dx = decalage + (avance + neutre) * poids + genou * levee * Math.sin(Math.PI * part) + corps.dx * (1 - poids)
        // Le membre se replie entre la hanche et la cheville ; le pied monte sans se déformer.
        let dy = corps.dy * (1 - poids)
        if (y > bas) dy += -hauteur - pointe * (x - dx - pied) * 0.16
        else if (y > haut) dy += (y - haut) * (1 - (cheville - haut) / (bas - haut))
        return [dx, dy]
    })
}

function preparer(poses, rig) {
    const dessin = poses[1]
    const corps = Buffer.from(dessin)
    const membres = liste => liste.map(membre => {
        const source = membre.pose === undefined ? dessin : poses[membre.pose]
        const image = decouper(source, masque(membre.contour))
        return { ...membre, image: membre.lointain ? assombrir(image) : image }
    })
    const derriere = membres(rig.derriere), devant = membres(rig.devant)
    const surPlace = [...rig.derriere, ...rig.devant].filter(membre => membre.pose === undefined)
    const vide = new Uint8Array(COTE * COTE)
    for (const contour of [...rig.effacer, ...surPlace.map(membre => membre.contour)]) {
        const zone = masque(contour)
        decouper(corps, zone, true)
        zone.forEach((dedans, rang) => { if (dedans) vide[rang] = 1 })
    }
    rongerBords(corps, vide)
    // Un aplat sombre évite de voir le décor à travers le corps quand un membre s'écarte.
    masque(rig.fond.contour).forEach((dedans, rang) => {
        if (dedans && corps[rang * 4 + 3] < 128) corps.set([...rig.fond.couleur, 255], rang * 4)
    })
    const parDessus = rig.parDessus ? decouper(dessin, masque(rig.parDessus)) : null
    return { corps, derriere, devant, parDessus }
}

function glissementDuCorps(cycle, rig) {
    const rebond = -1.2 * Math.cos(2 * TOUR * cycle + (rig.appui > 0.7 ? 0.8 : 0))
    const penche = rig.balancement * Math.sin(TOUR * cycle)
    return (x, y) => {
        let dy = rebond
        if (rig.ailes) {
            dy += 2.6 * Math.sin(TOUR * cycle) * doux((78 - x) / 50) * doux((92 - y) / 40)
            dy += 1.4 * Math.sin(TOUR * cycle - x / 10) * doux((44 - x) / 20) * doux((y - 60) / 20)
        }
        return [penche * borner((110 - y) / 110, 0, 1), dy]
    }
}

function marcheAuSol(poses, rig) {
    const { corps, derriere, devant, parDessus } = preparer(poses, rig)
    return Array.from({ length: IMAGES_MARCHE }, (_, rang) => {
        const cycle = rang / IMAGES_MARCHE
        const glissement = glissementDuCorps(cycle, rig)
        const [dx, dy] = glissement(COTE - 1, 90)
        const attache = { dx: Math.round(dx), dy: Math.round(dy) }
        const image = nouvelleImage()
        for (const membre of derriere) superposer(image, bougerMembre(membre, cycle, rig, attache))
        superposer(image, deformer(corps, glissement))
        for (const membre of devant) superposer(image, bougerMembre(membre, cycle, rig, attache))
        if (parDessus) superposer(image, deformer(parDessus, glissement))
        retirerMiettes(image, 78)
        return image
    })
}

const AILES = [
    { contour: [[5,26],[57,26],[62,36],[68,44],[68,56],[60,64],[52,66],[40,66],[27,71],[5,71]], epaule: 62, sens: -1 },
    { contour: [[99,28],[143,28],[143,77],[94,77],[96,60],[99,50]], epaule: 99, sens: 1 },
]

/** La Veilleuse vole : ses ailes battent, la pointe suit l'épaule avec un léger retard. */
function vol(poses) {
    const corps = Buffer.from(poses[1])
    const ailes = AILES.map(aile => ({ ...aile, image: decouper(corps, masque(aile.contour), true) }))
    return Array.from({ length: IMAGES_MARCHE }, (_, rang) => {
        const angle = TOUR * rang / IMAGES_MARCHE
        const rebond = -2 * Math.cos(angle - 0.9)
        const image = nouvelleImage()
        superposer(image, deformer(corps, (x, y) => {
            const souplesse = doux((y - 62) / 60)
            return [
                3.2 * Math.sin(angle - y / 17 + x / 40) * souplesse,
                rebond + 1.6 * Math.sin(angle - 1.2 - x / 30) * souplesse,
            ]
        }))
        for (const { image: aile, epaule, sens } of ailes) {
            superposer(image, deformer(aile, x => {
                const ecart = borner((x - epaule) * sens, 0, 60) / 50
                return [0, rebond - (19 * Math.cos(angle - 0.9 * ecart) + 1.5) * ecart ** 1.15]
            }))
        }
        retirerMiettes(image, 30)
        return image
    })
}

export const marche = (nom, poses) => nom === 'veilleuse' ? vol(poses) : marcheAuSol(poses, ARTICULATIONS[nom])
