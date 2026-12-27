import { describe, expect, it } from 'vitest'
import { mapLayout } from '@/testing/mapLayout'
import { buildMapDef, mapIsBuildable, mapIsCorridor, mapLaneStarts, mapPathDir } from './maps'

describe('buildMapDef', () => {
    it('reprend les cases du serveur sans en déduire d’autres', () => {
        const map = buildMapDef(mapLayout({ buildableCells: [{ x: 2, y: 0 }] }))
        expect(mapIsCorridor(map, 2, 1)).toBe(true)
        expect(mapIsBuildable(map, 2, 0)).toBe(true)
        expect(mapIsBuildable(map, 3, 0)).toBe(false)
        expect(mapIsBuildable(map, 2, 1)).toBe(false)
    })

    it('habille une carte connue et garde jouable une carte inconnue du web', () => {
        expect(buildMapDef(mapLayout({ id: 'autumn' }))).toMatchObject({ name: 'Le Val des feuilles', biome: 'autumn' })
        expect(buildMapDef(mapLayout({ id: 'volcan' }))).toMatchObject({ name: 'volcan', proceduralRoad: true })
    })

    it('délimite le lac par le rectangle qui englobe l’eau', () => {
        const map = buildMapDef(mapLayout({ waterCells: [{ x: 3, y: 0 }, { x: 1, y: 2 }] }))
        expect(map.lake).toEqual({ x0: 1, y0: 0, x1: 3, y1: 2 })
        expect(buildMapDef(mapLayout()).lake).toBeNull()
    })

    it('donne une entrée par voie', () => {
        const castle = { x: 4, y: 1 }
        const map = buildMapDef(mapLayout({ lanes: [[{ x: 0, y: 1 }, castle], [{ x: 4, y: 0 }, castle]] }))
        expect(mapLaneStarts(map)).toEqual([{ x: 0, y: 1 }, { x: 4, y: 0 }])
    })

    it('compte une seule fois les cases communes à deux voies', () => {
        const shared = [{ x: 3, y: 1 }, { x: 4, y: 1 }]
        const map = buildMapDef(mapLayout({ lanePaths: [[{ x: 2, y: 1 }, ...shared], [{ x: 3, y: 0 }, ...shared]] }))
        expect(map.path.pathCells).toHaveLength(4)
    })
})

describe('mapPathDir', () => {
    // Route en L : vers la droite, puis vers le bas.
    const map = buildMapDef(mapLayout({
        lanePaths: [[{ x: 0, y: 0 }, { x: 1, y: 0 }, { x: 2, y: 0 }, { x: 2, y: 1 }, { x: 2, y: 2 }]],
    }))

    it('suit le sens de marche des ennemis', () => {
        expect(mapPathDir(map, 0, 0)).toEqual({ dx: 1, dy: 0 })
        expect(mapPathDir(map, 2, 1)).toEqual({ dx: 0, dy: 1 })
    })

    it('hors du chemin, prend la direction de la case la plus proche', () => {
        expect(mapPathDir(map, 4, 1)).toEqual({ dx: 0, dy: 1 })
    })
})
