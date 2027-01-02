import { describe, expect, it } from 'vitest'
import { lands } from '../home/warScene'
import { buildMapDef } from './maps'
import { MAP_THEMES, duchyLabel } from './seasons'
import { mapLayout } from '@/testing/mapLayout'

describe('Noms des duchés', () => {
    it.each([
        ['spring', 'Valfleur · Printemps', 'Valfleur, duché du Printemps béni'],
        ['desert', 'Solkar · Été', 'Solkar, duché de l’Été ardent'],
        ['autumn', 'Akagane · Automne', 'Akagane, duché de l’Automne écarlate'],
        ['fourche', 'Nordheim · Hiver', 'Nordheim, duché de l’Hiver éternel'],
    ])('%s porte le même nom sur la carte du royaume et en partie', (id, court, complet) => {
        const map = buildMapDef(mapLayout({ id }))
        expect(duchyLabel(map)).toBe(court)
        expect(complet).toMatch(new RegExp(`^${map.name}, duché .*${MAP_THEMES[id].title}$`))
        expect(lands.find((land) => land.id === id)?.title).toBe(complet)
    })

    it('une carte ajoutée au serveur garde son identifiant', () => {
        expect(duchyLabel({ id: 'volcan', name: 'volcan' })).toBe('volcan')
    })
})
