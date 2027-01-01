import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

const lire = chemin => JSON.parse(readFileSync(new URL(chemin, import.meta.url), 'utf8'))
const { types } = lire('../../frontend-web/components/game/bestiary.json')

test('La démonstration couvre les quatre gardiens, toutes les troupes et le château', () => {
    const { cartes, scenes } = lire('../../client-godot/game/bench/siege.json')
    assert.deepEqual(cartes, ['spring', 'desert', 'autumn', 'fourche'])
    assert.equal(cartes.length, types.BOSS_WARLORD.origins.length)
    const acteurs = new Set()
    const effets = new Set()
    for (const scene of scenes) {
        const cibles = new Set(scene.tours.map(tour => tour.id))
        for (const [instant, evenement] of Object.entries(scene.evenements)) {
            assert.ok(Number(instant) >= 0 && Number(instant) < scene.duree)
            for (const [acteur, genre, cible] of evenement.frappes ?? []) {
                assert.ok(types[acteur], acteur)
                assert.ok(scene.ennemis[acteur], acteur)
                if (genre !== 'AURA') assert.ok(cibles.has(cible), cible)
                acteurs.add(acteur)
                effets.add(genre)
            }
            for (const id of evenement.castleAttacks ?? []) assert.ok(scene.ennemis[id])
            for (const id of evenement.stunnedTowers ?? []) assert.ok(cibles.has(id))
            for (const id of evenement.destroyedTowers ?? []) assert.ok(cibles.delete(id))
        }
    }
    assert.deepEqual(acteurs, new Set(Object.keys(types)))
    assert.deepEqual(effets, new Set(['AURA', 'BURST', 'CONTACT', 'RAY']))
    const dernier = scenes.at(-1)
    assert.ok(Object.values(dernier.evenements).some(e => e.castleAttacks?.length))
    assert.ok(Object.values(dernier.evenements).some(e => e.castleHp === 0))
})

test('Le test des boss est accessible dans le menu avant et après connexion', () => {
    for (const [ecran, menu] of [['login/Login', 'Accueil'], ['home/Home', 'Menu']]) {
        const scene = readFileSync(new URL(`../../client-godot/ui/${ecran}.tscn`, import.meta.url), 'utf8')
        const bouton = scene.split('\n\n').find(bloc => bloc.includes('text = "Test des boss"'))
        assert.ok(bouton, ecran)
        assert.ok(bouton.includes(`type="Button" parent="${menu}"`), ecran)
        assert.ok(bouton.includes('visible = false'), 'Le bouton reste masqué par défaut hors développement')
    }
})

test('Les contours de siège évitent les constructeurs interdits dans les constantes de Godot 4.7', () => {
    for (const script of ['DragonSolaire', 'EffetsSiege', 'FrappesTroupes', 'FrappesGardiens']) {
        const source = readFileSync(new URL(`../../client-godot/game/battle/${script}.gd`, import.meta.url), 'utf8')
        assert.doesNotMatch(source, /^\s*const\s+\w+[^=\n]*=\s*PackedVector2Array\s*\(/m,
            `${script} doit initialiser les contours au chargement`)
    }
})
