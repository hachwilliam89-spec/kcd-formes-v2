#!/usr/bin/env node
// Dessine les arbres et les rochers des quatre duchés : plusieurs essences et plusieurs
// âges par saison, éclairés du même côté que le plateau. Images versionnées, sans licence.
//
// Usage : node scripts/visual-export/peindre-arbres.mjs
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { bruit, ecrirePng, hasard, teinte } from './lib-peinture.mjs'

const racine = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..')
const LUMIERE = [-.55, -.72, .42] // de gauche, d'en haut, vers nous

function toile(l, h) {
    const image = new Uint8Array(l * h * 3), opaque = new Uint8Array(l * h)
    return {
        l, h, image, opaque,
        px(x, y, rampe, ton) {
            x = Math.round(x); y = Math.round(y)
            if (x < 0 || y < 0 || x >= l || y >= h) return
            const c = teinte(rampe, ton), n = y * l + x
            opaque[n] = 1; image[n * 3] = c[0]; image[n * 3 + 1] = c[1]; image[n * 3 + 2] = c[2]
        },
        plein(x, y) { return x >= 0 && y >= 0 && x < l && y < h && opaque[y * l + x] === 1 },
    }
}

/** Une branche qui s'affine, éclairée à gauche. */
function branche(t, x0, y0, x1, y1, e0, e1, rampe) {
    const n = Math.ceil(Math.hypot(x1 - x0, y1 - y0)) * 2
    for (let k = 0; k <= n; k++) {
        const a = k / n, x = x0 + (x1 - x0) * a, y = y0 + (y1 - y0) * a, e = e0 + (e1 - e0) * a
        for (let d = -e; d <= e; d += .5) {
            const ecorce = bruit((x + d) / 1.3, y / 3.5, 5) > .66 ? -.9 : 0
            t.px(x + d, y, rampe, 2.2 - d / Math.max(e, .8) * 1.5 + ecorce)
        }
    }
}

/** Masse de feuillage : des boules éclairées une à une, piquetées de feuilles. */
function feuillage(t, boules, rampe, graine, options = {}) {
    const { grain = 1, trous = .1, clair = 0 } = options
    const cx = boules.reduce((s, b) => s + b[0], 0) / boules.length
    const cy = boules.reduce((s, b) => s + b[1], 0) / boules.length
    const rayon = Math.max(...boules.map((b) => Math.hypot(b[0] - cx, b[1] - cy) + b[2]))
    // Les boules du bas et du fond d'abord, celles de la lumière ensuite.
    const ordre = [...boules].sort((a, b) => (b[1] + b[0] * .3) - (a[1] + a[0] * .3))
    for (const [bx, by, r] of ordre) {
        for (let y = Math.floor(by - r - 2); y <= by + r + 2; y++) for (let x = Math.floor(bx - r - 2); x <= bx + r + 2; x++) {
            const dx = (x - bx) / r, dy = (y - by) / (r * .86)
            const feuille = bruit(x / (1.9 * grain), y / (1.6 * grain), graine)
            const bord = Math.hypot(dx, dy) + (feuille - .5) * .5
            if (bord > 1) continue
            if (bord > .82 && feuille < trous * 2.4) continue
            const nz = Math.sqrt(Math.max(0, 1 - dx * dx - dy * dy))
            const local = dx * LUMIERE[0] + dy * LUMIERE[1] + nz * LUMIERE[2]
            const global = (x - cx) / rayon * LUMIERE[0] + (y - cy) / rayon * LUMIERE[1]
            let ton = 2.25 + local * 1.55 + global * 1.35 + (feuille - .5) * 2.1 + clair
            if (bord > .86 && dy > .1) ton -= 1.1
            if (hasard(x, y, graine + 3) > .965) ton += 1
            t.px(x, y, rampe, ton)
        }
    }
}

/** Feuillu : tronc fourchu et couronne de boules. `port` : rond, étalé ou élancé. */
function feuillu(graine, taille, rampe, bois, port = [1, .8], options = {}) {
    const l = Math.round(taille * 1.25 * port[0]) + 8, h = Math.round(taille * (port[1] + .34)) + 8
    const t = toile(l, h), cx = l / 2, pied = h - 2
    const r = taille * .5
    const tete = 4 + r * port[1]
    const e = Math.max(1.3, taille * .055)
    const pente = (hasard(graine, 1) - .5) * taille * .12
    const fourche = tete + r * port[1] * .45
    branche(t, cx, pied, cx + pente, fourche, e * 1.25, e, bois)
    for (const s of [-1, 0, 1]) branche(t, cx + s * e, pied, cx + s * e * 2.1, pied + 1, e * .6, .4, bois)
    branche(t, cx + pente, fourche + 2, cx - r * .5, tete, e * .8, .6, bois)
    branche(t, cx + pente, fourche + 3, cx + r * .55, tete - 1, e * .7, .6, bois)
    const boules = []
    const nombre = Math.round(8 + taille / 7)
    for (let k = 0; k < nombre; k++) {
        const a = k / nombre * Math.PI * 2 + hasard(graine, k, 2) * .8
        const d = k % 3 === 0 ? .25 : .62 + hasard(graine, k, 3) * .14
        boules.push([cx + pente * .6 + Math.cos(a) * r * port[0] * d, tete + Math.sin(a) * r * port[1] * d * (Math.sin(a) > 0 ? .72 : 1),
            r * (.36 + hasard(graine, k, 4) * .15)])
    }
    feuillage(t, boules, rampe, graine, options)
    return t
}

/** Conifère : étages de branches tombantes, chargés de neige ou non. */
function conifere(graine, taille, rampe, bois, neige = null) {
    const l = Math.round(taille * .66) + 6, h = taille + 6, t = toile(l, h), cx = Math.floor(l / 2), pied = h - 2
    branche(t, cx, pied, cx, h * .5, Math.max(1, taille * .04), 1, bois)
    const etages = Math.max(4, Math.round(taille / 8.5)), haut = 3, bas = pied - taille * .1
    for (let k = etages - 1; k >= 0; k--) {
        const y0 = haut + (bas - haut) * (k / etages) ** 1.06 - 2, y1 = haut + (bas - haut) * ((k + 1) / etages) ** 1.06 + 2
        const demi = (l / 2 - 2) * ((k + 1) / etages) ** .82
        for (let x = -Math.ceil(demi); x <= demi; x++) {
            const u = Math.abs(x) / demi
            const pointe = bruit((x + k * 17) / 2.1, k * 3.1, graine)
            const dessous = y1 - (1 - u) * (y1 - y0) * .12 - (pointe - .3) * 4.6 + u * u * 1.5
            const dessus = y0 + u ** .85 * (y1 - y0) * .8
            for (let y = Math.floor(dessus); y <= dessous; y++) {
                const v = (y - dessus) / Math.max(1, dessous - dessus)
                const aiguille = bruit((cx + x) / 1.4, y / 2.3, graine + 7)
                let ton = 3.1 - v * 2.3 - x / demi * 1.15 + (aiguille - .5) * 1.9
                let r = rampe
                const charge = bruit((cx + x) / 5, k * 2.3, graine + 9)
                if (neige && charge > .24 + u * .1 && v < .46 - u * .06 - (x > 0 ? .16 : 0) + (pointe - .5) * .6) { r = neige; ton = 4.4 - v * 3.2 - x / demi * 1.3 + (aiguille - .5) }
                t.px(cx + x, y, r, ton)
            }
        }
    }
    return t
}

/** Pin taillé par le vent : tronc tordu et plateaux de verdure. */
function pin(graine, taille, rampe, bois) {
    const l = Math.round(taille * 1.3) + 8, h = Math.round(taille * 1.12) + 6, t = toile(l, h)
    const points = [[l * .46, h - 2], [l * .56, h * .7], [l * .42, h * .46], [l * .54, h * .22]]
    for (let k = 0; k < 3; k++) branche(t, ...points[k], ...points[k + 1], taille * .05 * (1.35 - k * .3), taille * .05 * (1.05 - k * .3), bois)
    const plateaux = [[.24, .5, .22], [.76, .57, .2], [.8, .34, .17], [.3, .29, .19], [.54, .15, .24]]
    for (const [x, y, r] of plateaux) {
        branche(t, l * .5, h * (y + .1), l * x, h * y + 2, 1.2, .7, bois)
        const boules = []
        for (let k = -2; k <= 2; k++) boules.push([l * x + k * taille * r * .42, h * y + Math.abs(k) * 1.1, taille * r * (.5 - Math.abs(k) * .07)])
        feuillage(t, boules, rampe, graine + Math.round(x * 90), { trous: .05 })
    }
    return t
}

/** Palmier : stipe courbé et palmes qui retombent. */
function palmier(graine, taille, rampe, bois, dattes) {
    const l = Math.round(taille * 1.15) + 8, h = Math.round(taille * 1.18) + 6, t = toile(l, h)
    const penche = (hasard(graine, 1) - .5) * taille * .34, cx = l / 2 - penche * .5, tx = cx + penche, ty = h * .36
    const n = Math.round(h - 2 - ty)
    for (let k = 0; k <= n; k++) {
        const a = k / n, x = tx + (cx - tx) * a ** 1.7, y = ty + k, e = 1.2 + a * taille * .032
        for (let d = -e; d <= e; d += .5) t.px(x + d, y, bois, (k % 4 === 0 ? 1.1 : 2.9) - d / e * 1.3)
    }
    const palmes = 11
    const ordre = [...Array(palmes).keys()].sort((a, b) => Math.sin(b / palmes * 6.283) - Math.sin(a / palmes * 6.283))
    for (const k of ordre.reverse()) {
        const a = k / palmes * Math.PI * 2 + hasard(graine, k, 5) * .35, portee = taille * (.44 + hasard(graine, k, 6) * .12)
        const fx = Math.cos(a) * portee, leve = Math.sin(a) < 0 ? .34 : .1
        for (let s = 0; s <= 40; s++) {
            const u = s / 40, x = tx + fx * u, y = ty + Math.sin(a) * portee * .32 * u - Math.sin(u * Math.PI * .8) * portee * leve + u * u * portee * .5
            const large = Math.sin(Math.min(1, u * 1.15) * Math.PI) * taille * .085 + .6
            for (let d = -large * .4; d <= large; d += .5) {
                if (d > 1 && (s + Math.floor(d)) % 3 === 0) continue
                t.px(x - Math.sign(fx) * d * .35, y + d, rampe, 3.9 - Math.max(0, d) / large * 2.4 - (fx > 0 ? .7 : 0) - (Math.sin(a) > 0 ? .4 : 0) + (d < .5 ? .8 : 0))
            }
        }
    }
    if (dattes) for (let k = 0; k < 9; k++) t.px(tx - 3 + hasard(graine, k, 8) * 6, ty + 1 + hasard(graine, k, 9) * 5, dattes, 2 + hasard(graine, k, 7) * 3)
    return t
}

/** Arbre nu de l'hiver : ramure fine ourlée de neige. */
function ramure(graine, taille, bois, neige) {
    const l = Math.round(taille * 1.1) + 6, h = Math.round(taille * 1.15) + 6, t = toile(l, h), bouts = []
    const pousser = (x, y, a, long, e, n) => {
        const fx = x + Math.cos(a) * long, fy = y + Math.sin(a) * long
        branche(t, x, y, fx, fy, e, e * .6, bois)
        bouts.push([x, y, fx, fy, e])
        if (n === 0) return
        const suite = n > 2 ? 3 : 2
        for (let k = 0; k < suite; k++) pousser(fx, fy, a + (k - (suite - 1) / 2) * .78 + (hasard(graine, n * 7 + k, x | 0) - .5) * .5, long * .72, e * .62, n - 1)
    }
    pousser(l / 2, h - 2, -Math.PI / 2, taille * .34, taille * .05, 4)
    for (const [x0, y0, x1, y1, e] of bouts) if (Math.abs(x1 - x0) > Math.abs(y1 - y0) * .35) for (let k = 0; k <= 12; k++) {
        const a = k / 12
        t.px(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a - e - .5, neige, 4.4)
    }
    return t
}

/** Rocher à facettes franches, coiffé par la saison. */
function rocher(graine, largeur, hauteur, roche, depot, seuil) {
    const l = largeur + 4, h = hauteur + 4, t = toile(l, h), cx = l / 2
    const pics = [[-.12 + hasard(graine, 1) * .3, 1], [-.52, .5 + hasard(graine, 2) * .28], [.5, .42 + hasard(graine, 3) * .3]]
    const profil = (u) => {
        let p = 0
        for (const [c, f] of pics) p = Math.max(p, f * (1 - (Math.abs(u - c) / .66) ** 3.4))
        return p
    }
    for (let x = 0; x < l; x++) {
        const u = (x - cx) / (largeur / 2)
        if (Math.abs(u) > 1) continue
        const sommet = h - 2 - profil(u) * hauteur - (bruit(x / 3.2, graine, 4) - .5) * 4
        for (let y = Math.floor(sommet); y < h - 1 + (Math.abs(u) < .8 ? 1 : 0); y++) {
            const v = y - sommet
            // Plans obliques : chaque bande a son exposition.
            const plan = Math.floor((x * .9 + y * .45 + bruit(x / 7, y / 7, graine) * 9) / 6.5)
            const expose = hasard(plan, graine, 6)
            let ton = 2.5 - u * 1.25 + (expose - .5) * 1.7 - v / hauteur * 1.3 + (bruit(x / 2, y / 2, graine + 2) - .5) * .9
            const suivant = Math.floor(((x + 1) * .9 + y * .45 + bruit((x + 1) / 7, y / 7, graine) * 9) / 6.5)
            if (suivant !== plan) ton -= 1.2
            let r = roche
            if (v < hauteur * seuil * (.5 + bruit(x / 3, graine + 9, 7))) { r = depot; ton = 3.5 - v * .45 - u * 1.2 + (bruit(x / 1.5, y / 1.5, 9) - .5) * 1.6 }
            t.px(x, y, r, ton)
        }
    }
    return t
}

const CERISIER = ['6e2c52', '9c4169', 'c86082', 'e88aa0', 'f9b6bf', 'ffe3e0']
const CERISIER_PALE = ['7d4a72', 'a9688d', 'd093aa', 'ecb9c3', 'fbd9db', 'fff6f0']
const TILLEUL = ['17433c', '23623f', '3b8745', '66aa4a', '9bcb58', 'd6e880']
const CHENE = ['123438', '1b4f40', '2c7045', '4c914a', '7ab153', 'b4d468']
const ERABLE = ['5a1832', '8c2433', 'bf3a30', 'e65d30', 'fb8f3c', 'ffcd62']
const AMBRE = ['6b2a30', '9c4430', 'cf6a2e', 'ee9634', 'ffc24a', 'ffeb8c']
const GINKGO = ['6f4430', '9f6a2e', 'cf9a32', 'edc142', 'fce064', 'fff6ac']
const PIN = ['141f3a', '1b3747', '27554f', '3d7454', '6a955a', 'a9bb68']
const SAPIN = ['101c40', '17305a', '20496e', '31677f', '4f8a92', '84b4aa']
const PALME = ['12373a', '1b5744', '2d7a48', '539a48', '8bbb50', 'd0dc70']
const OLIVIER = ['2f3a38', '4a5a44', '6c7c50', '93a060', 'bac07a', 'dfdca0']
const ECORCE = ['2c1a33', '472a3c', '693f43', '8d5b4e', 'b07c60', 'd2a47c']
const BOULEAU = ['4b4358', '7d758a', 'b4acb4', 'd9d3ce', 'f1ebdf', 'fffaf0']
const STIPE = ['3f2433', '68403c', '8f6046', 'b58455', 'd6a86c', 'f0cd90']
const NEIGE = ['5b78b4', '86a5d4', 'b3cdea', 'd9e8f7', 'f4faff', 'ffffff']
const DATTES = ['7a2f2a', 'a8482a', 'd06f2c', 'ee9f3c', 'ffcb58', 'ffe79a']

const DUCHES = {
    spring: [
        feuillu(11, 62, CERISIER, ECORCE, [1.12, .78]), feuillu(12, 50, CERISIER, ECORCE, [1, .86]), feuillu(13, 38, CERISIER_PALE, ECORCE, [1.05, .84]),
        feuillu(14, 58, TILLEUL, ECORCE, [1, .92]), feuillu(15, 44, CHENE, ECORCE, [1.1, .8]), feuillu(16, 27, TILLEUL, ECORCE, [1, .95]),
    ],
    autumn: [
        feuillu(21, 62, ERABLE, ECORCE, [1.14, .76]), feuillu(22, 50, AMBRE, ECORCE, [1, .88]), feuillu(23, 38, ERABLE, ECORCE, [1, .86]),
        feuillu(24, 54, GINKGO, BOULEAU, [.8, 1.06], { grain: .9 }), pin(25, 52, PIN, ECORCE), feuillu(26, 28, AMBRE, ECORCE, [1, .92]),
    ],
    desert: [
        palmier(31, 62, PALME, STIPE, DATTES), palmier(36, 50, PALME, STIPE, null), palmier(33, 40, PALME, STIPE, DATTES),
        feuillu(34, 44, OLIVIER, ECORCE, [1.3, .5], { trous: .2 }), palmier(38, 30, PALME, STIPE, null), feuillu(35, 27, OLIVIER, ECORCE, [1.25, .6], { trous: .2 }),
    ],
    fourche: [
        conifere(41, 76, SAPIN, ECORCE, NEIGE), conifere(42, 62, SAPIN, ECORCE, NEIGE), conifere(43, 48, SAPIN, ECORCE, NEIGE),
        conifere(44, 66, PIN, ECORCE, NEIGE), ramure(45, 46, ECORCE, NEIGE), conifere(46, 32, SAPIN, ECORCE, NEIGE),
    ],
}
const ROCHES = {
    spring: [['2b2b45', '444563', '666884', '8c8f9f', 'b4b6b6', 'dedccc'], TILLEUL, .22],
    autumn: [['251d3a', '3c2e50', '5c4764', '7f6577', 'a98d8c', 'd4baa6'], AMBRE, .2],
    desert: [['4a2238', '733640', 'a25443', 'c8794c', 'e2a162', 'f7cb88'], ['8f4a3c', 'b76a40', 'd28b4e', 'e6ab62', 'f6cd84', 'ffe7ae'], .12],
    fourche: [['1f2650', '33407a', '4f65a3', '758dc0', 'a3bbdc', 'd9eaf6'], NEIGE, .34],
}
for (const [nom, arbres] of Object.entries(DUCHES)) {
    const dossier = path.join(racine, `client-godot/visuals/hd2d/${nom}`)
    const [roche, depot, seuil] = ROCHES[nom]
    const rochers = [rocher(51, 44, 25, roche, depot, seuil), rocher(52, 30, 18, roche, depot, seuil), rocher(53, 17, 10, roche, depot, seuil)]
    arbres.forEach((t, k) => ecrirePng(path.join(dossier, `essence-${k}.png`), t.l, t.h, t.image, t.opaque))
    rochers.forEach((t, k) => ecrirePng(path.join(dossier, `rocher-${k}.png`), t.l, t.h, t.image, t.opaque))
    if (process.env.PLANCHE) {
        // Planche de relecture, agrandie, hors du dépôt.
        const tous = [...arbres, ...rochers], E = 3, L = tous.reduce((s, t) => s + t.l + 4, 0) * E, H = 110 * E
        const g = new Uint8Array(L * H * 3).fill(110)
        let x0 = 0
        for (const t of tous) {
            for (let y = 0; y < t.h * E; y++) for (let x = 0; x < t.l * E; x++) {
                const n = Math.floor(y / E) * t.l + Math.floor(x / E), o = ((H - t.h * E + y) * L + x0 + x) * 3
                if (t.opaque[n]) for (let c = 0; c < 3; c++) g[o + c] = t.image[n * 3 + c]
            }
            x0 += (t.l + 4) * E
        }
        ecrirePng(path.join(process.env.PLANCHE, `arbres-${nom}.png`), L, H, g)
    }
}
