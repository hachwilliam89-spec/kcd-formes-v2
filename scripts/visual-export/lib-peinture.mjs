// Outils des peintres de la 2D HD : bruit répétable, pavage irrégulier, distances, PNG indexé.
import { deflateSync, crc32 } from 'node:zlib'
import { writeFileSync } from 'node:fs'

export function hasard(x, y, graine = 0) {
    let h = Math.imul(x | 0, 374761393) ^ Math.imul(y | 0, 668265263) ^ Math.imul(graine | 0, 2147483647 - 1640531526)
    h = Math.imul(h ^ (h >>> 13), 1274126177)
    h = Math.imul(h ^ (h >>> 16), 2246822519)
    return ((h ^ (h >>> 15)) >>> 0) / 4294967296
}

/** Bruit de valeurs lissé. `pl` et `ph` le répètent toutes les pl × ph mailles. */
export function bruit(x, y, graine = 0, pl = 0, ph = 0) {
    const i = Math.floor(x), j = Math.floor(y), a = x - i, b = y - j
    const u = a * a * (3 - 2 * a), v = b * b * (3 - 2 * b)
    const boucle = (n, p) => p ? ((n % p) + p) % p : n
    const g = (m, n) => hasard(boucle(m, pl), boucle(n, ph), graine)
    return (g(i, j) * (1 - u) + g(i + 1, j) * u) * (1 - v) + (g(i, j + 1) * (1 - u) + g(i + 1, j + 1) * u) * v
}

export function nuee(x, y, graine = 0) {
    return bruit(x, y, graine) * .55 + bruit(x * 2.1, y * 2.1, graine + 50) * .3 + bruit(x * 4.3, y * 4.3, graine + 90) * .15
}

/**
 * Pierres irrégulières en rangs décalés. Rend le tirage de la pierre, la distance au joint,
 * la place dans la pierre (dx, dy) et si le pixel est sur l'arête éclairée ou ombrée.
 */
export function pierres(l, h, desordre, graine, bl = 0, bh = 0) {
    const nl = bl ? bl / l : 0, nh = bh ? bh / h : 0
    const boucle = (n, p) => p ? ((n % p) + p) % p : n
    const germe = (m, n) => {
        const a = boucle(m, nl), b = boucle(n, nh)
        return [(m + .5 + (Math.abs(b) % 2 ? .5 : 0) + (hasard(a, b, graine) - .5) * desordre) * l,
            (n + .5 + (hasard(a, b, graine + 1) - .5) * desordre) * h]
    }
    const chercher = (x, y) => {
        const i = Math.floor(x / l), j = Math.floor(y / h)
        let d1 = 1e9, d2 = 1e9, mi = 0, mj = 0, ax = 0, ay = 0, bx = 0, by = 0
        for (let n = j - 2; n <= j + 2; n++) for (let m = i - 2; m <= i + 2; m++) {
            const [gx, gy] = germe(m, n)
            const d = ((x - gx) / l) ** 2 + ((y - gy) / h) ** 2
            if (d < d1) { d2 = d1; bx = ax; by = ay; d1 = d; mi = m; mj = n; ax = gx; ay = gy }
            else if (d < d2) { d2 = d; bx = gx; by = gy }
        }
        // Distance au plan médian des deux pierres, ramenée en pixels.
        const joint = (d2 - d1) / 2 / Math.hypot((bx - ax) / l / l, (by - ay) / h / h)
        return { joint, cle: mi * 4099 + mj, tirage: hasard(boucle(mi, nl), boucle(mj, nh), graine + 2), dx: (x - ax) / l, dy: (y - ay) / h }
    }
    return (x, y) => {
        const s = chercher(x + .5, y + .5)
        s.haut = s.joint < 2.1 && s.dy < -.08
        s.bas = s.joint < 2.1 && s.dy > .12
        return s
    }
}

/** Distance euclidienne, en pixels, au plus proche point qui répond au critère. */
export function distances(l, h, critere) {
    const INF = 1e12, g = new Float64Array(l * h)
    for (let n = 0; n < l * h; n++) g[n] = critere(n, 0) ? 0 : INF
    const taille = Math.max(l, h), f = new Float64Array(taille), v = new Int32Array(taille), z = new Float64Array(taille + 1)
    const passe = (nombre, pas, depart) => {
        for (let q = 0; q < nombre; q++) f[q] = g[depart + q * pas]
        let k = 0
        v[0] = 0; z[0] = -INF; z[1] = INF
        for (let q = 1; q < nombre; q++) {
            let s
            do { const r = v[k]; s = (f[q] + q * q - f[r] - r * r) / (2 * q - 2 * r) } while (s <= z[k] && --k > -1)
            k++; v[k] = q; z[k] = s; z[k + 1] = INF
        }
        k = 0
        for (let q = 0; q < nombre; q++) { while (z[k + 1] < q) k++; g[depart + q * pas] = (q - v[k]) ** 2 + f[v[k]] }
    }
    for (let x = 0; x < l; x++) passe(h, l, x)
    for (let y = 0; y < h; y++) passe(l, 1, y * l)
    return Float32Array.from(g, (d) => Math.min(999, Math.sqrt(d)))
}

const couleurs = new Map()
export function rvb(hex) {
    if (!couleurs.has(hex)) couleurs.set(hex, [0, 2, 4].map((k) => parseInt(hex.slice(k, k + 2), 16)))
    return couleurs.get(hex)
}

/** Un ton entier de la rampe : jamais de mélange, la palette reste courte. */
export function teinte(rampe, ton) {
    return rvb(rampe[Math.max(0, Math.min(rampe.length - 1, Math.round(ton)))])
}

/** PNG indexé si la palette tient en 256 couleurs, avec transparence en option (alpha nul). */
export function ecrirePng(fichier, l, h, image, opaque = null) {
    const index = new Map(), palette = [], trame = Buffer.alloc((l + 1) * h)
    if (opaque) { index.set(-1, 0); palette.push([0, 0, 0]) }
    for (let n = 0; n < l * h; n++) {
        const cle = opaque && !opaque[n] ? -1 : image[n * 3] << 16 | image[n * 3 + 1] << 8 | image[n * 3 + 2]
        if (!index.has(cle)) { index.set(cle, palette.length); palette.push([cle >> 16 & 255, cle >> 8 & 255, cle & 255]) }
        trame[Math.floor(n / l) * (l + 1) + 1 + n % l] = index.get(cle)
    }
    if (palette.length > 256) throw new Error(`${fichier} : ${palette.length} couleurs, la palette doit rester courte`)
    const u32 = (n) => { const b = Buffer.alloc(4); b.writeUInt32BE(n); return b }
    const bloc = (type, data) => { const b = Buffer.concat([Buffer.from(type), data]); return Buffer.concat([u32(data.length), b, u32(crc32(b))]) }
    writeFileSync(fichier, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
        bloc('IHDR', Buffer.concat([u32(l), u32(h), Buffer.from([8, 3, 0, 0, 0])])), bloc('PLTE', Buffer.from(palette.flat())),
        ...(opaque ? [bloc('tRNS', Buffer.from([0]))] : []),
        bloc('IDAT', deflateSync(trame, { level: 9 })), bloc('IEND', Buffer.alloc(0))]))
}
