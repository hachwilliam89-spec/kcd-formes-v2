// Contrôle les fichiers réellement consommés par Godot, après synchronisation.
import { readFileSync, existsSync } from 'node:fs'
import { strict as assert } from 'node:assert'
import { resolve } from 'node:path'

const racine = resolve(import.meta.dirname, '../../client-godot/assets')
const lire = nom => JSON.parse(readFileSync(resolve(racine, nom), 'utf8'))
const fichier = nom => assert.ok(existsSync(resolve(racine, nom)), nom)
for (const carte of ['desert', 'spring', 'autumn', 'fourche']) {
    const decor = lire('baked/' + carte + '/decor.json')
    assert.ok(decor.items.some(i => i.texture.includes('duchy-' + carte)), 'Château absent sur ' + carte)
    assert.ok(decor.presentation?.bestiaire?.GOBLIN?.body && decor.presentation.nom, 'Bestiaire absent sur ' + carte)
    for (const element of decor.items) fichier('baked/' + carte + '/' + element.texture)
}
for (const [type, acteur] of Object.entries(lire('bestiary/bestiary.json').types)) {
    for (let i = 0; i < acteur.origins.length; i++) fichier('bestiary/' + type + (i ? '-' + i : '') + '.png')
}
for (const saison of lire('fortifications/fortifications.json').seasons) fichier('fortifications/' + saison + '.png')
for (const nom of ['panel', 'slot', 'active', 'coin', 'banner', 'crests']) fichier('hud/' + nom + '.png')
console.log('Décors, bestiaire, fortifications et HUD disponibles pour Godot.')
