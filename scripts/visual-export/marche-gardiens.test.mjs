import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import test from 'node:test'
import { GARDIENS } from '../boss.mjs'
import { ARTICULATIONS, pas } from '../gardiens/marche.mjs'

const lire = chemin => readFileSync(new URL('../../' + chemin, import.meta.url), 'utf8')

test('Un pied posé recule exactement de la distance parcourue par le gardien', () => {
    const fiche = JSON.parse(lire('frontend-web/components/game/bestiary.json')).types.BOSS_WARLORD
    const catalogue = lire('client-godot/visuals/visual_catalog.tres')
    const bloc = catalogue.slice(catalogue.indexOf('type = "BOSS_WARLORD"'))
    const foulees = bloc.match(/foulees = PackedFloat32Array\(([^)]*)\)/)[1].split(',').map(Number)
    GARDIENS.forEach((nom, variante) => {
        if (nom === 'veilleuse') return assert.equal(foulees[variante], 0)
        const rig = ARTICULATIONS[nom]
        const recul = (pas(0, rig).avance - pas(rig.appui / 2, rig).avance) / (rig.appui / 2)
        const parCycle = recul * fiche.display / fiche.size
        assert.ok(Math.abs(parCycle - foulees[variante]) < 0.1, `${nom} : ${parCycle} pour une foulée de ${foulees[variante]}`)
    })
})

test('Le pied se pose et se lève sans saut', () => {
    for (const rig of Object.values(ARTICULATIONS)) {
        for (let cycle = 0; cycle < 1; cycle += 0.001) {
            const avant = pas(cycle, rig), apres = pas(cycle + 0.001, rig)
            assert.ok(Math.abs(apres.avance - avant.avance) < 0.3)
        }
    }
})

test('À quatre pattes, un seul membre quitte le sol à la fois', () => {
    for (const rig of [ARTICULATIONS.titan, ARTICULATIONS.dragon]) {
        for (let cycle = 0; cycle < 1; cycle += 0.01) {
            const leves = [0, 0.25, 0.5, 0.75].filter(phase => pas(cycle + phase, rig).levee > 0)
            assert.ok(leves.length <= 1)
        }
    }
})
