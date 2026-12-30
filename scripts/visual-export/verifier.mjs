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
const cinematique = lire('accueil/cinematique.json')
fichier('accueil/cinematique-dragon.png')
assert.equal(cinematique.salves.length, cinematique.cadence * 13, 'Période des salves incorrecte')
assert.ok(cinematique.salves.some(image => image.some(dessin => dessin[4] === -1)), 'Halo de salve absent')
assert.equal(cinematique.dragon.positions.length, cinematique.cadence * 24, 'Période du dragon incorrecte')
assert.ok(cinematique.dragon.positions.some(Boolean), 'Traversée du dragon absente')
console.log('Décors, bestiaire, fortifications, HUD et cinématique disponibles pour Godot.')
