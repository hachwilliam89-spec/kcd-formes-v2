// Kit d'interface pixel art de War Seasons (cadres 9-slice, boutons, icônes, blasons).
// Relancer avec : node scripts/ui-kit.mjs
// Direction : ardoise nuit, bronze/or ciselé, velours cramoisi et gemmes sarcelle.
// Zéro flou ni lissage : chaque pièce respecte une découpe 9-slice symétrique à l'échelle entière.
import { mkdirSync } from 'node:fs'
import { sheet } from './pixel.mjs'

const output = new URL('../frontend-web/public/ui-pixel/', import.meta.url)
mkdirSync(output, { recursive: true })

// Palettes enrichies pour l'habillage royal (contours prune sombre plutôt que noir pur).
const INK = '16111e'
const VOID = '0d0b16'
const GOLD = ['4d2824', '884c28', 'bd7a32', 'e8a842', 'ffd978', 'fff4c8']
const SILVER = ['282d46', '535c80', '8d9ab8', 'c6d2e8', 'edf4ff', 'ffffff']
const COBALT = ['14194a', '1f2b74', '2d409c', '455bc0', '6c84e2', 'a8bcff']
const SLATE = ['0f1722', '15202e', '1d2c3c', '293c50', '3c546c', '607e99']
const CRIMSON = ['2e0e1c', '4f1626', '78202f', 'a32d38', 'ce4747', 'f48266']
const JADE = ['102d38', '18505c', '228188', '3db8b4', '7be8d8', 'dcfff5']
const RUBY = ['3e1022', '70182e', 'a8263b', 'de404f', 'ff7a7a', 'ffd8cc']
const ICE = ['1c2e56', '275285', '3b89b8', '68c4e8', 'b4efff', 'ffffff']
const SPRING = ['24422c', '336a3c', '4e9a50', 'd4608c', 'ff9cc0', 'ffe4ee']
const DESERT = ['472e1c', '7d4f28', 'c28538', 'f0b844', 'ffe070', 'fff6cc']
const AUTUMN = ['3c1816', '6d241c', 'a63620', 'd95e26', 'ff9c3c', 'ffe29c']
const WINTER = ['1a2a48', '284770', '3f73a3', '6da8d4', 'b8e6ff', 'f4fcff']

function canvas(w, h) {
    const atlas = sheet(w, h)
    const cache = new Map()
    const put = (x, y, c) => {
        x = Math.round(x); y = Math.round(y)
        if (x < 0 || x >= w || y < 0 || y >= h) return
        if (!c) {
            atlas.pixels.writeUInt32BE(0, 1 + y * atlas.stride + 4 * x)
            return
        }
        if (!cache.has(c)) cache.set(c, parseInt(c.length === 6 ? c + 'ff' : c, 16))
        atlas.pixels.writeUInt32BE(cache.get(c), 1 + y * atlas.stride + 4 * x)
    }
    const rect = (x, y, rw, rh, c) => {
        for (let j = 0; j < rh; j++) for (let i = 0; i < rw; i++) put(x + i, y + j, c)
    }
    const dither = (x, y, rw, rh, a, b, step = 0) => {
        for (let j = 0; j < rh; j++) for (let i = 0; i < rw; i++) {
            const odd = (i + j) % 2 === 0
            put(x + i, y + j, step === 0 ? a : step === 1 ? (odd ? a : b) : b)
        }
    }
    const mirror4 = (x, y, c) => {
        put(x, y, c); put(w - 1 - x, y, c); put(x, h - 1 - y, c); put(w - 1 - x, h - 1 - y, c)
    }
    const mirrorX = (x, y, c) => { put(x, y, c); put(w - 1 - x, y, c) }
    const mirrorY = (x, y, c) => { put(x, y, c); put(x, h - 1 - y, c) }
    const hLine = (x0, x1, y, c) => { for (let x = x0; x <= x1; x++) put(x, y, c) }
    const vLine = (x, y0, y1, c) => { for (let y = y0; y <= y1; y++) put(x, y, c) }
    const gem = (cx, cy, pal) => {
        // Gemme losange 5×5 à facettes
        put(cx, cy - 2, INK); put(cx - 1, cy - 1, INK); put(cx + 1, cy - 1, INK)
        put(cx - 2, cy, INK); put(cx + 2, cy, INK)
        put(cx - 1, cy + 1, INK); put(cx + 1, cy + 1, INK); put(cx, cy + 2, INK)
        put(cx, cy - 1, pal[5]); put(cx - 1, cy, pal[4]); put(cx, cy, pal[3])
        put(cx + 1, cy, pal[2]); put(cx, cy + 1, pal[1])
    }
    const rivet = (x, y) => {
        put(x, y, GOLD[5]); put(x + 1, y, GOLD[3]); put(x, y + 1, GOLD[2]); put(x + 1, y + 1, GOLD[0])
    }
    const save = (name) => atlas.save(new URL(name, output))
    return { w, h, put, rect, dither, mirror4, mirrorX, mirrorY, hLine, vLine, gem, rivet, save }
}

// ── 1. Bordure ouvragée d'écran titre (48×48, découpe 9-slice 16px) ───────────
function buildScreenFrame() {
    const g = canvas(48, 48)
    // Bordure continue (extérieure → intérieure), transparente au centre.
    const bands = [
        [0, VOID], [1, INK], [2, GOLD[1]], [3, GOLD[4]], [4, GOLD[5]], [5, GOLD[2]], [6, GOLD[0]],
        [7, INK], [8, SLATE[1]], [9, SLATE[2]], [10, INK], [11, GOLD[3]], [12, GOLD[1]], [13, INK],
    ]
    for (const [k, c] of bands) {
        g.hLine(k, 47 - k, k, c)
        g.hLine(k, 47 - k, 47 - k, c)
        g.vLine(k, k, 47 - k, c)
        g.vLine(47 - k, k, 47 - k, c)
    }
    // Évidement des angles extérieurs pour une silhouette sculptée.
    for (const [x, y] of [[0, 0], [1, 0], [0, 1]]) g.mirror4(x, y, null)
    g.mirror4(2, 1, INK); g.mirror4(1, 2, INK)

    // Motifs de frise répétés sur les bords droits (centre 16..31).
    for (let i = 16; i <= 31; i += 4) {
        g.mirrorY(i + 1, 8, GOLD[3]); g.mirrorY(i + 2, 8, GOLD[4])
        g.mirrorY(i, 9, SLATE[4]); g.mirrorY(i + 3, 9, SLATE[0])
        g.mirrorX(8, i + 1, GOLD[3]); g.mirrorX(8, i + 2, GOLD[4])
        g.mirrorX(9, i, SLATE[4]); g.mirrorX(9, i + 3, SLATE[0])
    }
    // Médaillons de coin : plaque bronze élargie + volutes + cabochon sarcelle.
    for (let y = 1; y <= 14; y++) for (let x = 1; x <= 14; x++) {
        const d = x + y
        if (d <= 2 || d > 19) continue
        if (x === 14 || y === 14 || d === 19) g.mirror4(x, y, INK)
        else if (d >= 17) g.mirror4(x, y, GOLD[1])
        else if (d >= 15) g.mirror4(x, y, GOLD[4])
        else if (d >= 13) g.mirror4(x, y, GOLD[2])
        else if (x >= 3 && y >= 3 && x <= 10 && y <= 10) g.mirror4(x, y, SLATE[1])
    }
    // Crochets d'équerre dorés.
    for (let k = 11; k <= 15; k++) { g.mirror4(k, 1, GOLD[5]); g.mirror4(1, k, GOLD[5]) }
    g.mirror4(15, 1, INK); g.mirror4(1, 15, INK)
    // Volutes et pointes intérieures en L vers la scène.
    g.mirror4(11, 11, GOLD[4]); g.mirror4(12, 11, GOLD[5]); g.mirror4(11, 12, GOLD[5])
    g.mirror4(13, 12, GOLD[3]); g.mirror4(12, 13, GOLD[3])
    g.mirror4(14, 14, GOLD[4]); g.mirror4(15, 14, GOLD[2]); g.mirror4(14, 15, GOLD[2])
    g.mirror4(15, 15, INK)
    // Cabochons de coin.
    for (const [cx, cy] of [[6, 6], [41, 6], [6, 41], [41, 41]]) g.gem(cx, cy, JADE)
    g.save('frame-screen.png')
}

// ── 2. Panneau principal ardoise & laiton (36×36, découpe 12px) ─────────────
function buildPanel(name, fill, rim = GOLD, gemPal = JADE) {
    const g = canvas(36, 36)
    // Fond intérieur tramé (très discret pour garder la lisibilité du texte).
    g.dither(4, 4, 28, 28, fill[1], fill[0], 1)
    g.rect(5, 5, 26, 26, fill[1])
    // Bandes de relief intérieur.
    g.hLine(4, 31, 4, fill[2]); g.vLine(4, 4, 31, fill[2])
    g.hLine(4, 31, 31, fill[0]); g.vLine(31, 4, 31, fill[0])
    // Trame subtile sur les 2 rangées du bas pour donner du poids.
    g.dither(5, 26, 26, 5, fill[1], fill[0], 1)
    g.rect(5, 29, 26, 2, fill[0])
    // Cadre bronze biseauté (3 px d'or + double filet d'encre).
    const outer = [
        [0, VOID], [1, INK], [2, rim[4]], [3, rim[2]], [4, rim[0]], [5, INK],
    ]
    for (const [k, c] of outer) {
        g.hLine(k, 35 - k, k, c)
        g.hLine(k, 35 - k, 35 - k, k === 2 ? rim[1] : k === 3 ? rim[0] : c)
        g.vLine(k, k, 35 - k, c)
        g.vLine(35 - k, k, 35 - k, k === 2 ? rim[1] : k === 3 ? rim[0] : c)
    }
    // Reflet haut-gauche vif pour le volume directionnel.
    g.hLine(3, 32, 2, rim[5])
    g.vLine(2, 3, 28, rim[5])
    // Angles biseautés.
    for (const [x, y] of [[0, 0], [1, 0], [0, 1]]) g.mirror4(x, y, null)
    g.mirror4(2, 1, INK); g.mirror4(1, 2, INK)
    // Garnitures de coin ciselées (6×6).
    for (const [cx, cy] of [[4, 4], [30, 4], [4, 30], [30, 30]]) {
        g.rect(cx - 1, cy - 1, 4, 4, INK)
        g.rivet(cx, cy)
    }
    // Petits cabochons centraux de corniche dans la zone de coin (haut/bas)
    g.mirror4(8, 2, rim[5]); g.mirror4(2, 8, rim[5])
    g.mirror4(9, 4, rim[3]); g.mirror4(4, 9, rim[3])
    g.mirror4(6, 6, gemPal[3]); g.mirror4(7, 6, gemPal[1]); g.mirror4(6, 7, gemPal[1])
    // Petits tirets ciselés le long de la bordure répétable (12..23).
    for (let x = 13; x <= 22; x += 3) {
        g.put(x, 3, rim[4]); g.put(x + 1, 3, rim[1])
        g.put(x, 32, rim[2]); g.put(x + 1, 32, rim[0])
    }
    for (let y = 13; y <= 22; y += 3) {
        g.put(3, y, rim[4]); g.put(3, y + 1, rim[1])
        g.put(32, y, rim[2]); g.put(32, y + 1, rim[0])
    }
    g.save(name)
}

// ── 3. Alvéoles encastrées pour portraits / unités (24×24, découpe 6px) ──────
function buildSlot(name, fill, rim, glow = false) {
    const g = canvas(24, 24)
    g.dither(2, 2, 20, 20, fill[1], fill[0], 1)
    g.rect(3, 3, 18, 18, fill[1])
    // Ombre interne franche (impression de renfoncement)
    g.hLine(2, 21, 2, VOID); g.vLine(2, 2, 21, VOID)
    g.hLine(3, 20, 3, fill[0]); g.vLine(3, 3, 20, fill[0])
    // Cadre 2px
    g.hLine(0, 23, 0, INK); g.hLine(0, 23, 23, INK)
    g.vLine(0, 0, 23, INK); g.vLine(23, 0, 23, INK)
    g.hLine(1, 22, 1, rim[glow ? 5 : 3])
    g.vLine(1, 1, 22, rim[glow ? 4 : 2])
    g.hLine(1, 22, 22, rim[glow ? 2 : 0])
    g.vLine(22, 1, 22, rim[glow ? 2 : 0])
    g.mirror4(0, 0, null)
    // Coins brillants si actif
    if (glow) {
        g.mirror4(2, 2, rim[5]); g.mirror4(3, 2, rim[4]); g.mirror4(2, 3, rim[4])
    } else {
        g.mirror4(2, 2, rim[2])
    }
    g.save(name)
}

// ── 4. Boutons 9-slice (36×24, découpe 8px) : normal / survol / enfoncé ─────
function buildButton(name, body, trim, state) {
    const g = canvas(36, 24)
    const down = state === 'down'
    const hover = state === 'hover'
    const topOff = down ? 2 : 0
    const botOff = down ? 0 : 2
    const hi = hover ? body[4] : body[3]
    const mid = hover ? body[3] : body[2]
    const lo = hover ? body[2] : body[1]
    const edgeHi = hover ? trim[5] : trim[4]
    const edgeMid = hover ? trim[4] : trim[2]

    // Ombre portée solide (supprimée quand enfoncé).
    if (!down) g.rect(2, 22, 32, 2, VOID)

    // Contour extérieur d'encre.
    const y0 = topOff, y1 = 23 - botOff
    g.hLine(2, 33, y0, INK); g.hLine(2, 33, y1, INK)
    g.vLine(0, y0 + 2, y1 - 2, INK); g.vLine(35, y0 + 2, y1 - 2, INK)
    g.put(1, y0 + 1, INK); g.put(34, y0 + 1, INK); g.put(1, y1 - 1, INK); g.put(34, y1 - 1, INK)

    // Moulure or/bronze.
    g.hLine(2, 33, y0 + 1, edgeHi)
    g.hLine(2, 33, y1 - 1, trim[0])
    g.vLine(1, y0 + 2, y1 - 2, edgeMid)
    g.vLine(34, y0 + 2, y1 - 2, trim[1])
    g.hLine(2, 33, y0 + 2, trim[1])
    g.hLine(2, 33, y1 - 2, INK)
    g.vLine(2, y0 + 2, y1 - 2, INK)
    g.vLine(33, y0 + 2, y1 - 2, INK)

    // Face principale à 3 paliers + reflet supérieur net.
    const innerTop = y0 + 3, innerBot = y1 - 3
    const split = Math.floor((innerTop + innerBot) / 2)
    g.rect(3, innerTop, 30, innerBot - innerTop + 1, mid)
    g.rect(3, innerTop, 30, Math.max(1, split - innerTop), hi)
    g.dither(3, split, 30, 1, hi, mid, 1)
    g.rect(3, split + 1, 30, Math.max(1, innerBot - split), lo)
    g.hLine(4, 31, innerTop, hover ? body[5] : body[4])
    g.hLine(3, 32, innerBot, body[0])

    // Cabochons / rivets ronds 2×2 dans les coins de la marge fixe (jamais étirés verticalement).
    for (const rx of [4, 30]) {
        g.rivet(rx, y0 + 4)
        g.rivet(rx, y1 - 5)
    }
    g.save(`${name}${state === 'normal' ? '' : '-' + state}.png`)
}

// ── 5. Séparateur horizontal orné (96×11) ───────────────────────────────────
function buildDivider() {
    const g = canvas(96, 11)
    for (let x = 0; x < 42; x++) {
        const k = x / 41
        const c = k < 0.25 ? GOLD[0] : k < 0.55 ? GOLD[2] : k < 0.85 ? GOLD[4] : GOLD[5]
        g.mirrorX(x, 5, c)
        if (k > 0.35) g.mirrorX(x, 4, INK)
        if (k > 0.35) g.mirrorX(x, 6, INK)
        if (k > 0.72) g.mirrorX(x, 4, GOLD[2])
        if (k > 0.72) g.mirrorX(x, 6, GOLD[0])
    }
    // Pointes losange près du centre
    for (const x of [36, 40]) {
        g.mirrorX(x, 3, GOLD[4]); g.mirrorX(x, 7, GOLD[1])
        g.mirrorX(x, 2, INK); g.mirrorX(x, 8, INK)
    }
    // Gemme centrale sur plaque losange
    for (let j = -4; j <= 4; j++) {
        const span = 5 - Math.abs(j)
        g.hLine(48 - span, 47 + span, 5 + j, INK)
        if (span > 1) {
            g.hLine(48 - (span - 1), 47 + (span - 1), 5 + j, j < 0 ? GOLD[4] : GOLD[1])
        }
    }
    g.gem(48, 5, JADE)
    g.put(47, 5, JADE[4]); g.put(47, 4, JADE[5])
    g.save('divider-ornate.png')
}

// ── 6. Châssis de barre de progression (24×10, découpe 6px) ─────────────────
function buildBarFrame() {
    const g = canvas(24, 10)
    g.rect(2, 2, 20, 6, VOID)
    g.hLine(1, 22, 0, INK); g.hLine(1, 22, 9, INK)
    g.vLine(0, 1, 8, INK); g.vLine(23, 1, 8, INK)
    g.hLine(1, 22, 1, GOLD[4]); g.hLine(1, 22, 8, GOLD[1])
    g.vLine(1, 1, 8, GOLD[3]); g.vLine(22, 1, 8, GOLD[1])
    g.hLine(2, 21, 2, INK); g.hLine(2, 21, 7, INK)
    g.vLine(2, 2, 7, INK); g.vLine(21, 2, 7, INK)
    g.mirror4(0, 0, null)
    g.save('bar-hp-frame.png')
}

// ── 7. Bannière de titre ruban cramoisi (48×28, découpe 14px H / 8px V) ──────
function buildBanner() {
    const g = canvas(48, 28)
    // Plis latéraux repliés
    for (let y = 6; y <= 25; y++) {
        const edge = y <= 14 ? Math.max(0, 8 - y) : Math.min(8, y - 14)
        for (let x = 0; x <= 11; x++) {
            if (x < edge) continue
            const border = x === edge || y === 6 || y === 25
            g.mirrorX(x, y, border ? INK : y === 7 ? GOLD[4] : y === 24 ? GOLD[1] : CRIMSON[x < 6 ? 1 : 0])
        }
    }
    // Corps principal
    g.rect(9, 2, 30, 20, CRIMSON[2])
    g.rect(9, 2, 30, 4, CRIMSON[3])
    g.rect(9, 17, 30, 5, CRIMSON[1])
    g.hLine(9, 38, 1, INK); g.hLine(9, 38, 22, INK)
    g.hLine(9, 38, 2, GOLD[5]); g.hLine(9, 38, 3, GOLD[2])
    g.hLine(9, 38, 20, GOLD[2]); g.hLine(9, 38, 21, GOLD[0])
    g.vLine(8, 2, 21, INK); g.vLine(39, 2, 21, INK)
    g.vLine(9, 3, 20, GOLD[4]); g.vLine(38, 3, 20, GOLD[1])
    // Rivets
    for (const x of [11, 35]) { g.rivet(x, 5); g.rivet(x, 17) }
    g.save('banner-title.png')
}

// ── 8. Planche d'icônes pixel art 24×24 (12 icônes → 288×24) ────────────────
function paintAscii(g, ox, oy, rows, pal) {
    // 1re passe : contour encre automatique
    const h = rows.length, w = rows[0].length
    const has = (x, y) => x >= 0 && y >= 0 && x < w && y < h && rows[y][x] !== '.'
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
        if (has(x, y)) continue
        if (has(x - 1, y) || has(x + 1, y) || has(x, y - 1) || has(x, y + 1)) {
            g.put(ox + x, oy + y, INK)
        }
    }
    // 2e passe : pixels colorés
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
        const ch = rows[y][x]
        if (ch !== '.') g.put(ox + x, oy + y, pal[ch])
    }
}

function buildIcons() {
    const ICONS = [
        // 0: Château (Survie solo)
        {
            pal: { g: GOLD[4], G: GOLD[2], s: SLATE[4], S: SLATE[3], d: SLATE[2], r: CRIMSON[3], R: CRIMSON[4], w: 'fff1c2', o: '4d2d1e' },
            rows: [
                '.........RRrr...........',
                '.........RRrr...........',
                '.........g..............',
                '..g.g....g...g.g........',
                '..ggg...ggg..ggg........',
                '..sSs...sSs..sSs........',
                '..sSs.g.sSs.gsSs........',
                '..sSsgggsSsggsSs........',
                '..sSsSSSsssSSsSs........',
                '..sSdwSSwwwSSdSs........',
                '..sSsSSSsssSSsSs........',
                '..sSsSSGoooGSsSs........',
                '..sSsSSoooooSsSs........',
                '..dDdDDoooooDdDd........',
                '..dDdDDoooooDdDd........',
                '..GGGGGGGGGGGGGG........',
                '........................',
            ].map((r) => r.padEnd(20, '.').slice(0, 20)),
            ox: 2, oy: 4,
        },
        // 1: Bouclier (Coopération)
        {
            pal: { g: GOLD[4], G: GOLD[2], h: GOLD[5], b: JADE[3], B: JADE[2], c: JADE[4], d: JADE[1], r: CRIMSON[3] },
            rows: [
                '.....gggggggggg.....',
                '...ghGGGGGGGGGGg....',
                '..ghGbbbbbccccbGg...',
                '..gGbbbbbcbbbbbbG...',
                '..gGbbhbbhbbhbbbG...',
                '..gGbbBbbggbbBbbG...',
                '..gGbbBggggggBbbG...',
                '..gGbbBrrggrrBbbG...',
                '...gGbbBBggBBbbG....',
                '...gGBbBBggBBbBG....',
                '....gGBBBggBBBG.....',
                '.....gGBBggBBG......',
                '......gGddddG.......',
                '.......gGddG........',
                '........gGG.........',
                '.........g..........',
            ],
            ox: 2, oy: 4,
        },
        // 2: Épées croisées (Versus)
        {
            pal: { w: 'f4fbff', s: SLATE[5], S: SLATE[4], d: SLATE[2], g: GOLD[4], G: GOLD[2], r: CRIMSON[3], o: '5a2c22' },
            rows: [
                '..ws............sw..',
                '..wSs..........sSw..',
                '...wSs........sSw...',
                '....wSs......sSw....',
                '.....wSs....sSw.....',
                '......wSs..sSw......',
                '.......wSssSw.......',
                '........wSSw........',
                '.......sSwwSs.......',
                '......sS.dd.Ss......',
                '...g.sS......Ss.g...',
                '...ggG........Ggg...',
                '....gG........Gg....',
                '...o.g........g.o...',
                '..ro............or..',
                '..r..............r..',
            ],
            ox: 2, oy: 4,
        },
        // 3: Trophée / Couronne (Classement)
        {
            pal: { h: GOLD[5], g: GOLD[4], G: GOLD[3], d: GOLD[2], D: GOLD[1], r: RUBY[3], R: RUBY[4] },
            rows: [
                '..h..............h..',
                '.hg..h...hh...h..gh.',
                '.hg..gh..hg..hg..gh.',
                '.hgg.hg..hg..gh.ggh.',
                '..hggghgghhgghgggh..',
                '..hgGGggggggggGGgh..',
                '..hGgggrRgggRrgGgh..',
                '..hGgggRRgggRRgGgh..',
                '...hGGggggggggGGh...',
                '...hGGGGddddGGGGh...',
                '...DGGGGGGGGGGGGD...',
                '...DDddddddddddDD...',
                '....hhhhhhhhhhhh....',
                '....gGGGGGGGGGGg....',
            ],
            ox: 2, oy: 5,
        },
        // 4: Grimoire ouvert (Bestiaire)
        {
            pal: { g: GOLD[4], G: GOLD[2], p: 'fff4d6', P: 'dfd0a8', d: 'a89268', c: CRIMSON[3], C: CRIMSON[1], b: JADE[3] },
            rows: [
                '..ccccc..g..ccccc...',
                '.cpppppCgggCpppppc..',
                '.cpPPppCgGgCppPPpc..',
                '.cpPPPpCgGgCpPbPpc..',
                '.cpppppCgGgCppbbpc..',
                '.cpPPppCgGgCppbPpc..',
                '.cpppppCgGgCpppppc..',
                '.cpPPPpCgGgCpPPPpc..',
                '.cpPPPpCgGgCpppppc..',
                '.cpPPppCgGgCppPPpc..',
                '.cPPPPPCCCCCPPPPPc..',
                '.cGGGGGGGGGGGGGGGc..',
                '..cCCCCCCCCCCCCCc...',
            ],
            ox: 2, oy: 5,
        },
        // 5: Marteau de forge (Arsenal)
        {
            pal: { h: 'f0f6ff', s: SLATE[5], S: SLATE[4], d: SLATE[2], g: GOLD[4], G: GOLD[2], w: 'b86b39', W: '7c3e26' },
            rows: [
                '.....hhhssssssss....',
                '....hSSssssssSSSd...',
                '....hSSggggggSSSd...',
                '....dSSSSSSSSSSSd...',
                '.....dddggGggddd....',
                '........wWgW........',
                '........wWWw........',
                '........wWWw........',
                '........wWWw........',
                '........wWWw........',
                '........wWWw........',
                '.......gwWWwg.......',
                '.......gGGGGg.......',
                '........gggg........',
            ],
            ox: 2, oy: 5,
        },
        // 6: Flèche retour
        {
            pal: { h: GOLD[5], g: GOLD[4], G: GOLD[2], d: GOLD[1] },
            rows: [
                '........hg..........',
                '......hhgG..........',
                '....hhgggG..........',
                '..hhggggggGGGGGGGg..',
                '.hgggggggggggggggG..',
                '..ddGGGGGGDDDDDDDd..',
                '....ddGGGG..........',
                '......ddGG..........',
                '........dG..........',
            ],
            ox: 2, oy: 7,
        },
        // 7: Porte / Déconnexion
        {
            pal: { g: GOLD[4], G: GOLD[2], w: '9e5b32', W: '693721', d: '3f1e1a', r: CRIMSON[4] },
            rows: [
                '...gggggggggggg.....',
                '..gGwwwwwwwwwwGg....',
                '..gGwWWWWWWWWwGg....',
                '..gGwWddddddWwGg....',
                '..gGwWddddddWwGg....',
                '..gGwWdddrrdwGg.....',
                '..gGwWdddrrrrrrg....',
                '..gGwWdddrrdwGg.....',
                '..gGwWddddddWwGg....',
                '..gGwWddddddWwGg....',
                '..gGwWWWWWWWWwGg....',
                '..gGddddddddddGg....',
                '..GGGGGGGGGGGGGG....',
            ],
            ox: 2, oy: 5,
        },
        // 8: Son actif
        {
            pal: { h: GOLD[5], g: GOLD[4], G: GOLD[2], c: JADE[4], C: JADE[3] },
            rows: [
                '........hg..........',
                '......hhgG...c......',
                '..hhhhgggG....cc....',
                '..hggggggG..c..cc...',
                '..hggggggG...c..c...',
                '..hGGGGGGG...c..c...',
                '..dGGGGGGd..c..cc...',
                '......ddGd....cc....',
                '........dG...c......',
            ],
            ox: 2, oy: 7,
        },
        // 9: Son coupé
        {
            pal: { s: SLATE[4], S: SLATE[3], d: SLATE[2], r: RUBY[4], R: RUBY[3] },
            rows: [
                '........sS..........',
                '......sssS..r...r...',
                '..sssssssS...r.r....',
                '..sSSSSSSS....r.....',
                '..sSSSSSSS...R.R....',
                '..dDDDDDDd..R...R...',
                '......dddS..........',
                '........dS..........',
            ],
            ox: 2, oy: 8,
        },
        // 10: Pièce d'or
        {
            pal: { h: GOLD[5], g: GOLD[4], G: GOLD[3], d: GOLD[2], D: GOLD[1] },
            rows: [
                '.....hhgggg.....',
                '...hhgggGGGd....',
                '..hggGhhGGGGd...',
                '.hggGhggGGGGGd..',
                '.hgGGhggGGdGGd..',
                '.hgGGhgGGGdGGd..',
                '.hgGGhggggdGGd..',
                '.hGGGdGGGGdGGd..',
                '..dGGGddddGGd...',
                '...dGGGGGGGd....',
                '.....ddddd......',
            ],
            ox: 4, oy: 6,
        },
        // 11: Croix de fermeture
        {
            pal: { h: GOLD[5], g: GOLD[4], G: GOLD[2], r: RUBY[4], R: RUBY[2] },
            rows: [
                '.hg......gh.',
                '.hgg....ggh.',
                '..hgg..ggh..',
                '...hgrrgh...',
                '....gRRg....',
                '...hgrrgh...',
                '..dGg..gGd..',
                '.dGG....GGd.',
                '.dG......Gd.',
            ],
            ox: 6, oy: 7,
        },
    ]

    const g = canvas(24 * ICONS.length, 24)
    ICONS.forEach((ic, idx) => paintAscii(g, idx * 24 + ic.ox, ic.oy, ic.rows, ic.pal))
    g.save('icons.png')
}

// ── 9. Quatre blasons saisonniers pixel art (32×36 × 4 → 128×36) ────────────
function buildCrests() {
    const g = canvas(128, 36)
    const seasons = [
        { // 0: Printemps (émeraude + cerisier généreux)
            bg: SPRING,
            draw(ox) {
                // Tronc fin + racines
                g.rect(ox + 15, 19, 3, 8, '5a3222')
                g.put(ox + 14, 26, '432418'); g.put(ox + 18, 26, '432418')
                g.put(ox + 13, 18, '5a3222'); g.put(ox + 18, 18, '5a3222')
                // Canopée cerisier étoffée (fidèle à logo.webp)
                const crown = [
                    '.....pppppp.....',
                    '...ppPPPPPppp...',
                    '..pPPhPPPhPPpp..',
                    '.pPPPPPPPPPPPpp.',
                    '.pPPhPPPPPPpPPp.',
                    '..ppPPPpPPPppp..',
                    '...pppPPpPppp...',
                    '.....pppppp.....',
                ]
                paintAscii(g, ox + 8, 9, crown, { p: 'd45484', P: 'ff96bc', h: 'ffe8f2' })
                g.put(ox + 8, 20, 'ff96bc'); g.put(ox + 22, 19, 'ff96bc'); g.put(ox + 21, 23, 'ffe8f2')
                g.put(ox + 10, 24, '96d668'); g.put(ox + 21, 25, '96d668')
            },
        },
        { // 1: Été / Désert (ocre + soleil rayonnant)
            bg: DESERT,
            draw(ox) {
                const sun = [
                    '......g.......',
                    '..g..hHh..g...',
                    '...gHHHHHg....',
                    '..hHHhhhHHh...',
                    '.gHHhhhhhHHg..',
                    '..hHHhhhHHh...',
                    '...gHHHHHg....',
                    '..g..hHh..g...',
                    '......g.......',
                ]
                paintAscii(g, ox + 9, 8, sun, { g: 'c26d24', H: 'ffae28', h: 'fff08a' })
                // Dune au bas
                for (let x = 7; x < 25; x++) {
                    const y = 21 + Math.round(Math.sin((x - 7) * 0.35) * 2)
                    for (let j = y; j < 26; j++) g.put(ox + x, j, j === y ? 'ffe28a' : 'd9953e')
                }
            },
        },
        { // 2: Automne (carmin + feuille d'érable)
            bg: AUTUMN,
            draw(ox) {
                const leaf = [
                    '......r.......',
                    '.....rRr......',
                    '..r..rRr..r...',
                    '.rRrrRRRrrRr..',
                    '..rRRhRRhRr...',
                    '.rRRRhRhRRRr..',
                    '..rRRRRRRRr...',
                    '....rrRrr.....',
                    '......o.......',
                    '......o.......',
                    '......o.......',
                ]
                paintAscii(g, ox + 9, 10, leaf, { r: 'a6281c', R: 'e85224', h: 'ffd048', o: '6d2e1c' })
                g.put(ox + 10, 22, 'ffd048'); g.put(ox + 21, 14, 'ff9638')
            },
        },
        { // 3: Hiver / Fourche (saphir + flocon cristallin)
            bg: WINTER,
            draw(ox) {
                const flake = [
                    '......w.......',
                    '....w.w.w.....',
                    '..w..wcw..w...',
                    '...wwcwcww....',
                    '.w..ccwcc..w..',
                    'wwwwwwwwwwwww.',
                    '.w..ccwcc..w..',
                    '...wwcwcww....',
                    '..w..wcw..w...',
                    '....w.w.w.....',
                    '......w.......',
                ]
                paintAscii(g, ox + 9, 11, flake, { w: 'ffffff', c: '7cd8ff' })
                g.put(ox + 10, 9, 'b8f0ff'); g.put(ox + 22, 23, 'b8f0ff')
            },
        },
    ]

    seasons.forEach(({ bg, draw }, idx) => {
        const ox = idx * 32
        // Forme d'écu héraldique (largeur utile 28px, pointe à y=33).
        for (let y = 2; y <= 33; y++) {
            let half = 12
            if (y > 20) half = Math.max(0, Math.round(12 * (1 - ((y - 20) / 13.5) ** 1.35)))
            const x0 = 16 - half, x1 = 15 + half
            for (let x = x0; x <= x1; x++) {
                const border = y === 2 || y === 33 || x === x0 || x === x1
                const gilt = y === 3 || y === 4 || x === x0 + 1 || x === x1 - 1 || y >= 31 - Math.max(0, 12 - half) * 0.15
                const c = border ? INK
                    : gilt ? (x <= 15 && y < 18 ? GOLD[4] : GOLD[2])
                    : (x + y) % 2 === 0 ? bg[1] : bg[0]
                g.put(ox + x, y, c)
            }
        }
        // Highlight haut de l'écu
        g.hLine(ox + 5, ox + 26, 3, GOLD[5])
        // Liseré interne
        g.hLine(ox + 6, ox + 25, 5, INK)
        draw(ox)
        // Gemme en haut du bouclier
        g.gem(ox + 16, 4, GOLD)
    })
    g.save('crests.png')
}

buildScreenFrame()
buildPanel('panel-slate.png', SLATE, GOLD, JADE)
buildPanel('panel-crimson.png', CRIMSON, GOLD, RUBY)
buildPanel('panel-cobalt.png', COBALT, SILVER, ICE)
buildSlot('panel-slot.png', SLATE, GOLD, false)
buildSlot('panel-slot-active.png', ['2a1d18', '3d291e', '5c3c24'], GOLD, true)
buildSlot('panel-pedestal.png', COBALT, SILVER, true)
for (const state of ['normal', 'hover', 'down']) {
    buildButton('btn-crimson', CRIMSON, GOLD, state)
    buildButton('btn-slate', SLATE, GOLD, state)
    buildButton('btn-gold', ['703b14', 'a45b1c', 'd98628', 'f4b43e', 'ffdf74', 'fff8cc'], GOLD, state)
}
buildDivider()
buildBarFrame()
buildBanner()
buildIcons()
buildCrests()

console.log('Kit UI pixel art généré dans', output.pathname)
