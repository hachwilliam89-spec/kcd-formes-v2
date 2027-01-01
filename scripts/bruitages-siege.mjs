// Synthèse hors ligne, sans échantillons externes. Régénérer avec Node et FFmpeg.
// Le moteur de jeu lit les fichiers MP3 habituels.
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

const frequence = 44100
const tau = 2 * Math.PI

function creer(nom, duree, niveau, construire) {
    const signal = new Float64Array(Math.round(frequence * duree))
    let graine = 1753
    function bruit() {
        graine = Math.imul(graine, 1664525) + 1013904223 >>> 0
        return graine / 2147483648 - 1
    }
    // Une impulsion, puis la résonance amortie du matériau. Les durées sont en ms.
    function couche(debut, attaque, chute, gain, source) {
        const premier = Math.round(debut * frequence / 1000)
        for (let i = premier; i < signal.length; i++) {
            const t = (i - premier) / frequence
            const enveloppe = (1 - Math.exp(-1000 * t / attaque)) * Math.exp(-1000 * t / chute)
            signal[i] += source(t) * gain * enveloppe
        }
    }
    function choc(debut, hz, chute, gain) {
        couche(debut, 0.6, chute, gain, t =>
            Math.sin(tau * hz * (t + 0.002 * (1 - Math.exp(-120 * t)))))
    }
    // La différence des deux filtres passe-bas isole une bande de frottement.
    function souffle(debut, grave, aigu, attaque, chute, gain) {
        let bas = 0, haut = 0
        const a = 1 - Math.exp(-tau * grave / frequence)
        const b = 1 - Math.exp(-tau * aigu / frequence)
        couche(debut, attaque, chute, gain, () => {
            const entree = bruit()
            bas += a * (entree - bas)
            haut += b * (entree - haut)
            return haut - bas
        })
    }
    construire(choc, souffle, bruit)
    // Quelques réflexions courtes, sans réverbération tonale entre deux salves.
    for (let i = signal.length - 1; i >= 0; i--) {
        if (i >= 613) signal[i] += signal[i - 613] * 0.12
        if (i >= 1447) signal[i] -= signal[i - 1447] * 0.065
    }
    const energie = signal.reduce((s, v) => s + v * v, 0) / signal.length
    const gain = 10 ** (niveau / 20) / Math.sqrt(energie)
    const sortie = Buffer.alloc(signal.length * 2)
    for (let i = 0; i < signal.length; i++) {
        const fin = Math.min(1, (signal.length - i - 1) / 600)
        sortie.writeInt16LE(Math.round(26400 * fin * Math.tanh(signal[i] * gain)), 2 * i)
    }
    const fichier = fileURLToPath(new URL('../frontend-web/public/sounds/' + nom + '.mp3', import.meta.url))
    const resultat = spawnSync(process.env.FFMPEG || 'ffmpeg', ['-v', 'error', '-y', '-f', 's16le',
        '-ar', String(frequence), '-ac', '1', '-i', '-', '-b:a', '128k', fichier], { input: sortie })
    if (resultat.error) throw resultat.error
    if (resultat.status !== 0) throw Error(resultat.stderr.toString())
}

creer('shoot_arrow', 0.25, -19, (choc, souffle) => {
    // Claquement de corde, vibration des branches et passage des plumes.
    souffle(0, 900, 6900, 0.5, 9, 0.9)
    choc(1, 295, 23, 0.29)
    choc(2, 592, 17, 0.12)
    souffle(6, 1250, 4300, 21, 33, 1.15)
    souffle(21, 320, 1850, 15, 36, 0.94)
})
creer('shoot_bolt', 0.36, -16.5, (choc, souffle) => {
    // Cran de fer, détente lourde puis butée du rail.
    souffle(0, 700, 6200, 0.4, 8, 1.1)
    choc(2, 730, 13, 0.14)
    choc(8, 137, 38, 0.45)
    choc(9, 265, 22, 0.26)
    souffle(8, 220, 3200, 3, 29, 1.4)
    souffle(21, 80, 1200, 10, 48, 1.7)
    choc(43, 372, 15, 0.17)
    souffle(45, 600, 4500, 0.4, 14, 0.6)
})
creer('shoot_catapult', 0.46, -17, (choc, souffle) => {
    for (const t of [0, 29, 49, 64]) {
        choc(t, 213 + t, 11, 0.16)
        souffle(t, 380, 3300, 0.4, 8, 0.68)
    }
    souffle(18, 110, 1500, 29, 58, 1.35)
    choc(80, 103, 55, 0.5)
    choc(81, 196, 21, 0.32)
    souffle(80, 120, 3100, 1, 23, 1.7)
    souffle(90, 50, 750, 14, 52, 2.1)
})
creer('impact_hit', 0.21, -19, (choc, souffle) => {
    souffle(0, 550, 4700, 0.3, 10, 0.87)
    souffle(1, 80, 900, 1, 26, 2.6)
    choc(1, 144, 16, 0.34)
    choc(3, 318, 12, 0.12)
})
creer('catapult_impact', 0.65, -17.5, (choc, souffle, bruit) => {
    choc(1, 74, 57, 0.36)
    choc(2, 133, 34, 0.24)
    souffle(0, 350, 4200, 0.4, 13, 1.17)
    souffle(1, 45, 650, 3, 93, 3.2)
    for (let i = 0; i < 17; i++) {
        const instant = 18 + i * 14 + bruit() * 6
        const poids = 1 - i / 18
        souffle(instant, 700, 5200, 0.6, 12, 0.65 * poids)
        choc(instant, 540 + 310 * bruit(), 10, 0.11 * poids)
    }
})
