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
    const blocs = lire('DecorAccueil.tscn').split('\n\n')
    for (const nom of ['Titre', 'Logo']) {
        const bloc = blocs.find(texte => texte.startsWith(`[node name="${nom}"`))
        assert.ok(bloc, nom)
        const ancre = cote => Number(bloc.match(new RegExp(`anchor_${cote} = ([0-9.]+)`))?.[1] ?? 0)
        assert.equal(ancre('left'), ancre('right'), nom)
        assert.equal(ancre('top'), ancre('bottom'), nom)
    }
})
