#!/usr/bin/env node
// Peint en pixel art le sol et les falaises des quatre duchés, d'après la forme du terrain
// calculée par le client (TerrainHd), puis le sol de l'écran de choix (ReliefDuche). Aucun sprite sous licence : les images sont versionnées.
//
// Usage : node scripts/visual-export/peindre-terrain.mjs [carte...]
import { execFileSync } from 'node:child_process'
import fs from 'node:fs'
import os from 'node:os'
import path from 'node:path'
import { fileURLToPath } from 'node:url'
import { ecrirePng, hasard, bruit, nuee, pierres, distances, teinte } from './lib-peinture.mjs'
import { DUCHES } from './duches-peinture.mjs'

const P = 24 // pixels peints par case
const racine = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../..')
const RIVE = 0, VOIE = 1, TERRASSE = 2, CRETE = 3

function lireChamps(dossier, nom) {
    const entete = JSON.parse(fs.readFileSync(path.join(dossier, `${nom}.json`), 'utf8'))
    const octets = fs.readFileSync(path.join(dossier, `${nom}.bin`))
    const reels = new Float32Array(octets.buffer, octets.byteOffset, octets.length / 4)
    const [l, h] = entete.cotes
    entete.valeur = (etage, x, y) => {
        // x et y en cases du monde ; même interpolation que le maillage.
        const u = Math.min(l - 1.001, Math.max(0, (x - entete.origine[0]) * entete.finesse))
        const v = Math.min(h - 1.001, Math.max(0, (y - entete.origine[1]) * entete.finesse))
        const i = Math.floor(u), j = Math.floor(v), a = u - i, b = v - j
        const o = etage * l * h + j * l + i
        return (reels[o] * (1 - a) + reels[o + 1] * a) * (1 - b) + (reels[o + l] * (1 - a) + reels[o + l + 1] * a) * b
    }
    return entete
}

function peindre(nom, dossier) {
    const decor = JSON.parse(fs.readFileSync(path.join(racine, `client-godot/visuals/hd2d/${nom}/decor.json`), 'utf8'))
    const sortie = path.join(racine, `client-godot/visuals/hd2d/${nom}`)
    peindreSol(DUCHES[nom], decor.disposition, lireChamps(dossier, nom), path.join(sortie, 'terrain.png'))
    falaise(DUCHES[nom], path.join(sortie, 'falaise.png'))

    // Le plateau de l'écran de choix est plus petit : ses mosaïques aussi.
    const plateau = lireChamps(dossier, `plateau-${nom}`)
    const medaillons = plateau.medaillons.map((m) => ({ ...DUCHES[nom].medaillons[0], x: m.x, y: m.y, r: m.part * P }))
    peindreSol({ ...DUCHES[nom], medaillons, oasis: undefined }, plateau.disposition, plateau,
        path.join(racine, `client-godot/ui/home/plateau/sol-${nom}.png`))
}

function peindreSol(duche, grille, champs, fichier) {
    const [ox, oy] = champs.origine
    const L = (champs.cotes[0] - 1) / champs.finesse * P, H = (champs.cotes[1] - 1) / champs.finesse * P
    const cle = (x, y) => `${x},${y}`
    const ensemble = (cases) => new Set(cases.map((c) => cle(c.x, c.y)))
    const constructibles = ensemble(grille.buildableCells), voies = ensemble(grille.corridorCells), eaux = ensemble(grille.waterCells)
    const lac = grille.waterCells.length ? {
        x0: Math.min(...grille.waterCells.map((c) => c.x)), x1: Math.max(...grille.waterCells.map((c) => c.x)),
        y0: Math.min(...grille.waterCells.map((c) => c.y)), y1: Math.max(...grille.waterCells.map((c) => c.y)),
    } : null
    const pont = (x, y) => lac && voies.has(cle(x, y)) && x >= lac.x0 && x <= lac.x1 && y >= lac.y0 && y <= lac.y1
        && Math.abs(y - grille.castle.y) > 1

    // Étage de chaque pixel, puis distance signée à chaque contour.
    const etage = new Int8Array(L * H)
    for (let j = 0; j < H; j++) for (let i = 0; i < L; i++) {
        const x = ox + (i + .5) / P, y = oy + (j + .5) / P
        let k = -1
        for (let e = champs.etages - 1; e >= 0; e--) if (champs.valeur(e, x, y) > 0) { k = e; break }
        etage[j * L + i] = k
    }
    const versHaut = distances(L, H, (n, e) => etage[n] >= TERRASSE && e === 0, 1)
    const auPied = distances(L, H, (n) => etage[n] === VOIE || etage[n] === RIVE, 1)
    // Distance au bord du replat courant, du côté bas et du côté haut.
    const bordBas = new Float32Array(L * H).fill(99), bordHaut = new Float32Array(L * H).fill(99)
    for (let e = 0; e < champs.etages; e++) {
        const plusHaut = distances(L, H, (n) => etage[n] > e), plusBas = distances(L, H, (n) => etage[n] < e)
        for (let n = 0; n < L * H; n++) if (etage[n] === e) { bordHaut[n] = plusHaut[n]; bordBas[n] = plusBas[n] }
    }
    const axes = distances(L, H, (() => {
        const trace = new Uint8Array(L * H)
        for (const voie of grille.lanePaths) for (let k = 1; k < voie.length; k++) {
            const a = voie[k - 1], b = voie[k]
            for (let t = 0; t <= P; t++) {
                const x = Math.round((a.x + (b.x - a.x) * t / P + .5 - ox) * P), y = Math.round((a.y + (b.y - a.y) * t / P + .5 - oy) * P)
                trace[y * L + x] = 1
            }
        }
        return (n) => trace[n] === 1
    })())
    // Terre battue : autour des bâtiments et le long des sentiers des hameaux.
    const foulees = champs.motifs.filter((m) => duche.foules.includes(m.kind)).map((m) => ({ x: m.x, y: m.y, r: m.halte ? .85 : .95 }))
    // Chaque lieu est relié à son plus proche voisin déjà desservi : un réseau sans boucle.
    const sentiers = []
    for (let k = 1; k < foulees.length; k++) {
        const a = foulees[k]
        const b = foulees.slice(0, k).reduce((m, c) => Math.hypot(c.x - a.x, (c.y - a.y) * 1.3) < Math.hypot(m.x - a.x, (m.y - a.y) * 1.3) ? c : m)
        if (Math.hypot(a.x - b.x, a.y - b.y) < 4.2) sentiers.push([a, b])
    }
    const fouler = (x, y) => {
        let f = 0
        const ondule = y + (nuee(x / 1.7, y / 1.7, 71) - .5) * .9
        for (const [a, b] of sentiers) {
            const lx = b.x - a.x, ly = b.y - a.y
            const u = Math.max(0, Math.min(1, ((x - a.x) * lx + (ondule - a.y) * ly) / (lx * lx + ly * ly || 1)))
            f = Math.max(f, .78 - Math.hypot(x - a.x - u * lx, (ondule - a.y - u * ly) * 1.25) * 1.5)
        }
        for (const m of foulees) f = Math.max(f, 1 - Math.hypot((x - m.x) * .85, (y - m.y - .05) * 1.5) / m.r)
        return f
    }
    const troncs = champs.motifs.filter((m) => ['tree', 'blossom', 'fir'].includes(m.kind))
    const sousArbre = (x, y) => {
        let f = 0
        for (const m of troncs) f = Math.max(f, 1 - Math.hypot((x - m.x) * .8, (y - m.y) * 1.2) / 1.15)
        return f
    }

    const image = new Uint8Array(L * H * 3)
    const poser = (i, j, c) => {
        if (i < 0 || j < 0 || i >= L || j >= H) return
        const o = (j * L + i) * 3
        image[o] = c[0]; image[o + 1] = c[1]; image[o + 2] = c[2]
    }
    const lire = (i, j) => { const o = (j * L + i) * 3; return [image[o], image[o + 1], image[o + 2]] }
    const tons = new Float32Array(L * H)
    const genre = new Uint8Array(L * H) // 0 sol, 1 voie, 2 terre battue, 3 rive, 4 bois
    const pave = pierres(duche.pave.l, duche.pave.h, duche.pave.desordre, duche.graine)

    for (let j = 0; j < H; j++) for (let i = 0; i < L; i++) {
        const n = j * L + i, k = etage[n]
        const x = ox + (i + .5) / P, y = oy + (j + .5) / P, cx = Math.floor(x), cy = Math.floor(y)
        const c = cle(cx, cy)
        if (k === VOIE && pont(cx, cy)) { genre[n] = 4; planche(i, j, n); continue }
        if (k === VOIE) { genre[n] = 1; paver(i, j, n, x, y); continue }
        if (k <= RIVE) { genre[n] = 3; greve(i, j, n); continue }
        solNaturel(i, j, n, x, y, c, k)
    }

    function planche(i, j, n) {
        const rang = Math.floor(j / 5), dans = j - rang * 5
        const bout = (i + (rang % 2) * 31) % 62
        let t = 2.6 + (hasard(rang, Math.floor((i + (rang % 2) * 31) / 62), 3) - .5) * 1.5
        if (dans === 0) t += 1
        if (dans === 4) t -= 1.7
        if (bout === 0) t -= 1.3
        if (hasard(Math.floor(i / 7), j, 8) > .84 && dans > 0 && dans < 4) t -= .7
        if ((bout === 2 || bout === 59) && dans === 2) t = 0
        if (bordHaut[n] < 4) t -= 1
        poser(i, j, teinte(duche.bois, t))
    }

    function paver(i, j, n, x, y) {
        const s = pave(i, j)
        const grand = nuee(i / 46, j / 34, duche.graine + 4)
        const usure = nuee(i / 15 + 40, j / 12, duche.graine + 9)
        const axe = axes[n] / P
        // Le passage des convois a poli le milieu, la saison regagne les bords.
        const milieu = Math.max(0, 1 - axe / 1.15)
        const gagne = usure + (1 - Math.min(1, bordHaut[n] / (P * .55))) * .34 - milieu * .12
        let t = 2.9 + (grand - .5) * 1.25 + milieu * .32 + (s.tirage - .5) * .85 * duche.pave.contraste
        let rampe = duche.voie
        if (gagne > duche.pave.recouvre) {
            // Sable, mousse, feuilles ou neige recouvrent les pierres.
            rampe = duche.depot
            t = 2.5 + (grand - .5) * 1.6 + (bruit(i / 3, j / 2, 5) - .5) * 1.5
        } else {
            if (s.joint < .9) { t -= 1.25 * duche.pave.contraste; if (gagne > duche.pave.recouvre - .13 && hasard(i, j, 2) > .35) { rampe = duche.depot; t += 1 } }
            else if (s.haut) t += .62
            else if (s.bas) t -= .5
            if (hasard(i, j, 7) > .982) t -= .7
        }
        // Ombre portée du talus : franche au pied, puis tramée.
        const b = bordHaut[n]
        if (b < 2.5) t -= 1.7
        else if (b < 5.5) t -= 1.0
        else if (b < 9) t -= (i + j) % 2 ? .75 : .3
        for (const m of duche.medaillons) {
            const dx = i - (m.x - ox) * P, dy = j - (m.y - oy) * P, r = Math.hypot(dx, dy)
            if (r < m.r + 2) { const d = medaillon(m, dx, dy, r, t, s); if (d) { t = d[1]; rampe = d[0] } }
        }
        tons[n] = t
        poser(i, j, teinte(rampe, t))
    }

    /** Mosaïque incrustée dans la route, usée elle aussi. */
    function medaillon(m, dx, dy, r, t, s) {
        const efface = nuee((dx + 300) / 9, (dy + m.x * 31) / 8, 17) > .68
        const a = Math.atan2(dy, dx)
        const onde = Math.cos(a * m.pointes)
        const etoile = m.r * (.5 + .24 * onde)
        const anneau = Math.abs(r - m.r) < 1.1 || Math.abs(r - m.r * .84) < .7
        if (r > m.r + 1) return [duche.voie, t - .9]
        if (efface) return null
        if (anneau) return [duche.voie, 1.5]
        if (r > m.r * .84) return [Math.floor((a + Math.PI) * m.r / 5.5) % 2 ? duche.mosaique : duche.voie, 3.3 + (dy < 0 ? .4 : -.3)]
        if (r < m.r * .2) return [duche.accent, r < m.r * .12 ? 4.2 : 2.6]
        if (Math.abs(r - m.r * .2) < .9) return [duche.voie, 1.5]
        if (Math.abs(r - etoile) < .8) return [duche.voie, 1.7]
        if (r < etoile) return [duche.mosaique, 2.7 + (Math.sin(a * m.pointes) > 0 ? .9 : 0) + (s.tirage - .5) * .6]
        return [duche.voie, 3.7 + (s.tirage - .5) * .7 - (s.joint < .9 ? .8 : 0)]
    }

    function greve(i, j, n) {
        let t = 2.3 + (nuee(i / 18, j / 8, 31) - .5) * 2.4
        if (bordBas[n] < 3) t -= 1.3
        if (bordHaut[n] < 9) t -= (9 - bordHaut[n]) * .18
        if (bruit(i / 2.4, j / 1.6, 12) > .8) t += 1
        tons[n] = t
        poser(i, j, teinte(duche.rive, t))
    }

    function solNaturel(i, j, n, x, y, c, k) {
        const grand = nuee(i / 52, j / 36, duche.graine)
        const moyen = nuee(i / 13, j / 9, duche.graine + 1)
        const foule = Math.max(0, fouler(x, y)) + (moyen - .5) * .85
        let rampe = duche.sol
        if (duche.oasis && champs.chute && !constructibles.has(c)) {
            const d = Math.hypot((x - champs.chute[0]) * .62, y - champs.chute[1]) + (moyen - .5) * 1.5
            if (d < 1.55) { rampe = duche.oasis; genre[n] = 5 }
        }
        let t = duche.ton + (grand - .5) * 2.1 + (moyen - .5) * 1.1
        if (k > TERRASSE) t -= .12 * (k - TERRASSE)
        if (foule > .3 && !constructibles.has(c) && genre[n] !== 5) {
            genre[n] = 2
            rampe = duche.terre
            t = 2.7 + (moyen - .5) * 2 + (bruit(i / 2.2, j / 1.7, 3) > .76 ? .8 : 0) - (foule < .36 ? .9 : 0)
        } else {
            t = duche.matiere(t, i, j, { bruit, nuee, hasard })
            if (constructibles.has(c)) t = parcelle(t, i, j)
        }
        t -= Math.max(0, sousArbre(x, y)) * .5
        // Arête éclairée au bord du replat, ombre au pied du talus voisin.
        if (bordBas[n] < 1.6) t += 1.15
        else if (bordBas[n] < 3.2) t += .45
        const b = bordHaut[n]
        if (b < 3) t -= 1.7
        else if (b < 7) t -= 1
        else if (b < 12) t -= (i + j) % 2 ? .8 : .25
        tons[n] = t
        poser(i, j, teinte(rampe, t))
    }

    /** Emplacement de tour : un carré de sol préparé, à peine bordé. */
    function parcelle(t, i, j) {
        const u = ((i % P) + P) % P, v = ((j % P) + P) % P
        const bord = Math.min(u, v, P - 1 - u, P - 1 - v)
        const coin = Math.min(u, P - 1 - u) + Math.min(v, P - 1 - v)
        if (bord < 2 || coin < 6) return t - .12
        if (bord === 2 || coin === 6) return t + (v > P / 2 ? -.95 : .8)
        return duche.ton + .42 + (t - duche.ton) * .45
    }

    // --- Petites touches posées une à une -----------------------------------------
    const tampon = (motif, i, j, rampe, ecart = 0) => {
        for (let y = 0; y < motif.length; y++) for (let x = 0; x < motif[y].length; x++) {
            const s = motif[y][x]
            if (s === '.') continue
            const px = i + x - (motif[y].length >> 1), py = j + y - motif.length + 1
            if (px < 0 || py < 0 || px >= L || py >= H) continue
            const o = py * L + px
            if (s === '-') { poser(px, py, teinte(duche.rampes[genre[o]] ?? duche.sol, tons[o] - 1.1)); continue }
            poser(px, py, teinte(rampe, +s + ecart))
        }
    }
    let graine = duche.graine * 1000
    const tirer = () => hasard(graine++, 11, 29)
    for (const semis of duche.semis) {
        const essais = Math.round(L * H / 1000 * semis.densite)
        for (let e = 0; e < essais; e++) {
            const i = Math.floor(tirer() * L), j = Math.floor(tirer() * H), choix = tirer(), rang = tirer()
            const n = j * L + i
            if (!semis.ou.includes(genre[n])) continue
            const c = cle(Math.floor(ox + i / P), Math.floor(oy + j / P))
            if (constructibles.has(c) && choix > (semis.parcelle ?? .12)) continue
            if (semis.nappe !== undefined && nuee(i / semis.pas, j / (semis.pas * .7), semis.graine) < semis.nappe) continue
            if (semis.pied && bordHaut[n] > semis.pied * (.3 + rang)) continue
            if (semis.axe && axes[n] / P < semis.axe) continue
            const motif = semis.motifs[Math.floor(rang * semis.motifs.length * 7.3) % semis.motifs.length]
            tampon(motif, i, j, duche.couleurs[semis.couleur] ?? duche[semis.couleur], semis.suit ? tons[n] - 2.6 : 0)
        }
    }
    ecrirePng(fichier, L, H, image)
    console.log(`${path.relative(racine, fichier)} : ${L}×${H}, ${Math.round(fs.statSync(fichier).size / 1024)} Ko`)
}

/** Paroi répétable : blocs taillés par le temps, bancs horizontaux ou orgues de glace. */
function falaise(duche, fichier) {
    const L = 192, H = 96, image = new Uint8Array(L * H * 3), f = duche.falaise
    const bloc = pierres(f.l, f.h, f.desordre, duche.graine + 3, L, H)
    for (let j = 0; j < H; j++) for (let i = 0; i < L; i++) {
        const flou = bruit(i / 16, j / 12, 41, 12, 8)
        const s = bloc(i + (flou - .5) * 7, j + (bruit(i / 12, j / 16, 43, 16, 6) - .5) * 5)
        // Chaque bloc a sa pente : la lumière vient du haut à gauche.
        let t = 2.35 + (s.tirage - .5) * 1.5 + (-s.dx * (.5 + s.tirage) * .55 - s.dy * .9)
        t += (bruit(i / 4, j / 3, 44, 48, 32) - .5) * 1.1
        if (f.bancs) {
            const banc = Math.sin(j / f.bancs * Math.PI * 2 + (flou - .5) * 3)
            t = t * .45 + 1.3 + banc * .75 + (bruit(i / 24, j / 2, 45, 8, 48) - .5) * 1.7
            if (banc < -.86) t -= 1.1
        }
        // La fente n'est noire que sous un bloc ; par-dessus, l'arête accroche la lumière.
        const fente = bruit(i / 9, j / 7, 46, 192 / 9, 96 / 7)
        if (s.joint < 1.1) t += s.dy > .05 || s.dx > .3 ? -1.9 + fente * .7 : .55
        else if (s.haut) t += .8
        else if (s.bas) t -= .6
        // Éclats secondaires dans les gros blocs.
        if (Math.abs(bruit((i + j * .6) / 11, (j - i * .3) / 9, 49, 0, 0) - .5) < .022 && s.joint > 2) t -= 1
        let rampe = duche.roche
        const mousse = bruit(i / 12, j / 8, 47, 16, 12) + (s.haut ? .1 : 0)
        if (mousse > f.mousse && s.joint >= 1 && hasard(i >> 1, j, 48) > .25) { rampe = duche.sol; t += .2 }
        const o = (j * L + i) * 3, c = teinte(rampe, t)
        image[o] = c[0]; image[o + 1] = c[1]; image[o + 2] = c[2]
    }
    ecrirePng(fichier, L, H, image)
}

const dossier = fs.mkdtempSync(path.join(os.tmpdir(), 'terrain-'))
execFileSync('godot', ['--headless', '--path', path.join(racine, 'client-godot'),
    '--script', path.join(racine, 'scripts/visual-export/champs-terrain.gd'), '--', dossier], { stdio: ['ignore', 'ignore', 'inherit'] })
for (const nom of process.argv.length > 2 ? process.argv.slice(2) : Object.keys(DUCHES)) peindre(nom, dossier)
fs.rmSync(dossier, { recursive: true })
