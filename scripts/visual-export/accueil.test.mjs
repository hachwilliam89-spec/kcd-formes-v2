import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

const lire = nom => readFileSync(new URL('../../client-godot/ui/home/' + nom, import.meta.url), 'utf8')

test('Le reflet anime un paramètre déclaré du shader dès l’ouverture', () => {
    const script = lire('DecorAccueil.gd')
    const shader = lire('reflet_titre.gdshader')
    assert.match(shader, /uniform float position_reflet\b/)
    assert.doesNotMatch(script, /tween_property\(reflet, "shader_parameter\/position_reflet"/)
    assert.match(script, /set_shader_parameter\(&?"position_reflet",/)
})

test('Les ancres ne redimensionnent pas le titre et le logo après leur mise en page', () => {
    // L'écu est un enfant du titre, placé par TitreJeu.gd sans aucune ancre.
    assert.doesNotMatch(lire('TitreJeu.gd'), /anchor|preset/)
    for (const nom of ['DecorAccueil.tscn', '../boot/Boot.tscn']) {
        const bloc = lire(nom).split('\n\n').find(texte => texte.startsWith('[node name="Titre"'))
        assert.ok(bloc, nom)
        const ancre = cote => Number(bloc.match(new RegExp(`anchor_${cote} = ([0-9.]+)`))?.[1] ?? 0)
        assert.equal(ancre('left'), ancre('right'), nom)
        assert.equal(ancre('top'), ancre('bottom'), nom)
    }
})

test('Depuis le choix du duché en solo, la carte sauvegardée propose la reprise avant toute création', () => {
    const accueil = lire('Home.gd')
    const libelle = accueil.split('func _libelle_action(')[1].split('\nfunc ')[0]
    const lancement = accueil.split('func _lancer_partie(')[1].split('\nfunc ')[0]
    assert.match(libelle, /if _declencheur == _accueil and _reprise\.disponible_sur\(carte\):\s+return "Reprendre la survie"/)
    assert.match(lancement, /if _declencheur == _accueil and _reprise\.disponible_sur\(carte\):\s+Router\.reprendre_solo\(_reprise\)\s+return\s+_lancer\.call\(carte\)/)
})
