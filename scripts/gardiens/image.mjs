// Lecture, découpe et déformation d'images RGBA, sans dépendance ni lissage :
// chaque pixel de sortie est copié d'un pixel source, le grain reste celui du dessin.
import { readFileSync } from 'node:fs'
import { inflateSync } from 'node:zlib'

export const COTE = 144

export const nouvelleImage = () => Buffer.alloc(COTE * COTE * 4)
const position = (x, y) => (y * COTE + x) * 4

function predicteur(filtre, gauche, haut, coin) {
    if (filtre === 1) return gauche
    if (filtre === 2) return haut
    if (filtre === 3) return (gauche + haut) >> 1
    if (filtre !== 4) return 0
    const estimation = gauche + haut - coin
    const ecarts = [gauche, haut, coin].map(valeur => Math.abs(estimation - valeur))
    return [gauche, haut, coin][ecarts.indexOf(Math.min(...ecarts))]
}

/** Lit un PNG RGBA 8 bits non entrelacé et le découpe en poses carrées. */
export function lirePoses(fichier) {
    const png = readFileSync(fichier)
    const largeur = png.readUInt32BE(16), hauteur = png.readUInt32BE(20)
    if (png[24] !== 8 || png[25] !== 6 || png[28] !== 0 || hauteur !== COTE) throw Error('PNG inattendu : ' + fichier)
    const morceaux = []
    for (let debut = 8; debut < png.length;) {
        const taille = png.readUInt32BE(debut)
        if (png.toString('latin1', debut + 4, debut + 8) === 'IDAT') morceaux.push(png.subarray(debut + 8, debut + 8 + taille))
        debut += taille + 12
    }
    const brut = inflateSync(Buffer.concat(morceaux))
    const pas = largeur * 4
    const pixels = Buffer.alloc(pas * hauteur)
    for (let y = 0; y < hauteur; y++) {
        const filtre = brut[y * (pas + 1)]
        for (let i = 0; i < pas; i++) {
            const gauche = i < 4 ? 0 : pixels[y * pas + i - 4]
            const haut = y ? pixels[(y - 1) * pas + i] : 0
            const coin = y && i >= 4 ? pixels[(y - 1) * pas + i - 4] : 0
            pixels[y * pas + i] = brut[y * (pas + 1) + 1 + i] + predicteur(filtre, gauche, haut, coin)
        }
    }
    return Array.from({ length: largeur / COTE }, (_, rang) => {
        const pose = nouvelleImage()
        for (let y = 0; y < COTE; y++) {
            const debut = y * pas + rang * COTE * 4
            pixels.copy(pose, position(0, y), debut, debut + COTE * 4)
        }
        return pose
    })
}

/** Masque d'un polygone, contour compris. */
export function masque(points) {
    const resultat = new Uint8Array(COTE * COTE)
    const cotes = points.map((point, rang) => [point, points[(rang + 1) % points.length]])
    for (let y = 0; y < COTE; y++) {
        for (let x = 0; x < COTE; x++) {
            let dedans = false
            for (const [[ax, ay], [bx, by]] of cotes) {
                if ((ay > y) !== (by > y) && x < (bx - ax) * (y - ay) / (by - ay) + ax) dedans = !dedans
            }
            if (dedans) resultat[y * COTE + x] = 1
        }
    }
    for (const [[ax, ay], [bx, by]] of cotes) {
        const pas = Math.max(Math.abs(bx - ax), Math.abs(by - ay), 1)
        for (let i = 0; i <= pas; i++) {
            const x = Math.round(ax + (bx - ax) * i / pas), y = Math.round(ay + (by - ay) * i / pas)
            if (x >= 0 && x < COTE && y >= 0 && y < COTE) resultat[y * COTE + x] = 1
        }
    }
    return resultat
}

/** Copie les pixels du masque et les retire de `source` si `retirer` est vrai. */
export function decouper(source, zone, retirer = false) {
    const morceau = nouvelleImage()
    zone.forEach((garde, rang) => {
        if (!garde) return
        source.copy(morceau, rang * 4, rang * 4, rang * 4 + 4)
        if (retirer) source.fill(0, rang * 4, rang * 4 + 4)
    })
    return morceau
}

/** `glissement(x, y)` donne le déplacement [dx, dy] vu depuis le pixel d'arrivée. */
export function deformer(source, glissement) {
    const resultat = nouvelleImage()
    for (let y = 0; y < COTE; y++) {
        for (let x = 0; x < COTE; x++) {
            const [dx, dy] = glissement(x, y)
            const sx = x - Math.round(dx), sy = y - Math.round(dy)
            if (sx < 0 || sx >= COTE || sy < 0 || sy >= COTE) continue
            source.copy(resultat, position(x, y), position(sx, sy), position(sx, sy) + 4)
        }
    }
    return resultat
}

export function superposer(fond, calque) {
    for (let i = 0; i < fond.length; i += 4) {
        const dessus = calque[i + 3] / 255
        if (!dessus) continue
        const dessous = fond[i + 3] / 255 * (1 - dessus)
        const total = dessus + dessous
        for (let canal = 0; canal < 3; canal++) {
            fond[i + canal] = Math.round((calque[i + canal] * dessus + fond[i + canal] * dessous) / total)
        }
        fond[i + 3] = Math.round(total * 255)
    }
}

/** Assombrit un membre pour le placer de l'autre côté du corps. */
export function assombrir(source, part = 0.74) {
    const resultat = Buffer.from(source)
    for (let i = 0; i < resultat.length; i += 4) {
        resultat[i] *= part
        resultat[i + 1] *= part
        resultat[i + 2] *= part * 1.08
    }
    return resultat
}

export function voisins(rang) {
    const x = rang % COTE
    const liste = []
    if (x > 0) liste.push(rang - 1)
    if (x < COTE - 1) liste.push(rang + 1)
    if (rang >= COTE) liste.push(rang - COTE)
    if (rang < COTE * (COTE - 1)) liste.push(rang + COTE)
    return liste
}

/** Retire le contour à demi transparent resté au bord d'un membre enlevé. */
export function rongerBords(image, vide) {
    for (let passe = 0; passe < 3; passe++) {
        const bords = []
        for (let rang = 0; rang < COTE * COTE; rang++) {
            const alpha = image[rang * 4 + 3]
            if (!vide[rang] && alpha < 200 && voisins(rang).some(voisin => vide[voisin])) bords.push(rang)
        }
        for (const rang of bords) {
            image.fill(0, rang * 4, rang * 4 + 4)
            vide[rang] = 1
        }
    }
}

/** Retire les miettes détachées sous `ligne` ; au-dessus, les pétales flottent exprès. */
export function retirerMiettes(image, ligne, taille = 30) {
    const vus = new Uint8Array(COTE * COTE)
    for (let depart = 0; depart < vus.length; depart++) {
        if (vus[depart] || !image[depart * 4 + 3]) continue
        const amas = [depart]
        vus[depart] = 1
        for (let i = 0; i < amas.length; i++) {
            for (const voisin of voisins(amas[i])) {
                if (vus[voisin] || !image[voisin * 4 + 3]) continue
                vus[voisin] = 1
                amas.push(voisin)
            }
        }
        if (amas.length >= taille || depart < ligne * COTE) continue
        for (const rang of amas) image.fill(0, rang * 4, rang * 4 + 4)
    }
}
