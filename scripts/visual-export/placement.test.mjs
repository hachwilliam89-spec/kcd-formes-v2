import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

const lire = nom => readFileSync(new URL('../../client-godot/' + nom, import.meta.url), 'utf8')

test('Le test des tours est proposé avec celui des boss avant et après connexion', () => {
    for (const [ecran, menu] of [['login/Login', 'Accueil'], ['home/Home', 'Menu']]) {
        const scene = lire('ui/' + ecran + '.tscn')
        const bouton = scene.split('\n\n').find(bloc => bloc.includes('text = "Test des tours"'))
        assert.ok(bouton, ecran)
        assert.ok(bouton.includes(`type="Button" parent="${menu}"`))
        assert.ok(bouton.includes('visible = false'))
        assert.ok(scene.includes('text = "Test des boss"'))
    }
})

test('Le plateau d’essai reste indépendant des parties et du compte', () => {
    const source = lire('game/bench/EssaiPlacement.gd')
    assert.doesNotMatch(source, /\b(?:Api|StompClient|HTTPRequest)\b/)
    assert.doesNotMatch(source, /\bSession\.(?!is_logged_in\()/)
    const scene = lire('game/bench/EssaiPlacement.tscn')
    for (const [, chemin] of scene.matchAll(/path="res:\/\/([^"]+)"/g)) lire(chemin)
    for (const [, nom] of source.matchAll(/%([A-Z]\w+)/g)) {
        const bloc = scene.split('\n\n').find(partie => partie.startsWith(`[node name="${nom}"`))
        assert.ok(bloc?.includes('unique_name_in_owner = true'), nom)
    }
})

test('Le panneau explique comment essayer les niveaux après la pose', () => {
    assert.match(lire('game/bench/EssaiPlacement.gd'), /Sélectionne une tour posée/)
})
