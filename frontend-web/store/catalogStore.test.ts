import { beforeEach, describe, expect, it, vi } from 'vitest'
import api from '@/lib/api'
import { mapLayout } from '@/testing/mapLayout'
import {
    floodWavesLabel, getForecast, getMapDef, getSeasonalRules, percentOff, towerLevel, towerRangeAt,
    useCatalogStore, type TowerSpec,
} from './catalogStore'

const archer: TowerSpec = {
    type: 'ARCHER', cost: 50, damageType: 'SINGLE_TARGET', attackSpeed: 1, splashRadius: 0,
    heavyTargetMultiplier: 1, unlockWave: 0, placement: 'OFF_CORRIDOR', maxCount: 0,
    levels: [
        { level: 1, damage: 10, range: 3, maxHp: 100, upgradeCost: 40 },
        { level: 2, damage: 18, range: 4, maxHp: 150, upgradeCost: 0 },
    ],
}
const wall: TowerSpec = {
    ...archer, type: 'WALL', placement: 'ON_CORRIDOR',
    levels: [
        { level: 1, damage: 0, range: 0, maxHp: 300, upgradeCost: 30 },
        { level: 2, damage: 0, range: 1, maxHp: 500, upgradeCost: 0 },
    ],
}
const calm = { type: 'NONE', flooded: false, affectedCells: [], fogCells: [] } as const

const catalog = () => useCatalogStore.getState()

/** Réponses du backend, par adresse. */
function serve(routes: Record<string, unknown>) {
    return vi.spyOn(api, 'get').mockImplementation(async (url) => {
        if (!(url in routes)) throw new Error(`Adresse inattendue : ${url}`)
        return { data: routes[url] }
    })
}

const routes = {
    '/api/v1/towers': [archer, wall],
    '/api/v1/maps': ['desert', 'spring'],
    '/api/v1/versus/sends': [{ type: 'GOBLIN', cost: 10, income: 1 }],
    '/api/v1/maps/desert': mapLayout(),
    '/api/v1/maps/spring': mapLayout({ id: 'spring' }),
    '/api/v1/maps/desert/forecast?wave=1': calm,
    '/api/v1/maps/spring/forecast?wave=1': { ...calm, type: 'SPRING', hail: true },
}

beforeEach(() => {
    useCatalogStore.setState(useCatalogStore.getInitialState(), true)
})

describe('chargement du catalogue', () => {
    it('rassemble tours, cartes, prévisions et envois', async () => {
        serve(routes)
        await catalog().load()
        expect(catalog().status).toBe('ready')
        expect(catalog().towers.map((t) => t.type)).toEqual(['ARCHER', 'WALL'])
        expect(catalog().maps.map((m) => m.id)).toEqual(['desert', 'spring'])
        expect(catalog().sends).toHaveLength(1)
        expect(getForecast('spring', 1)?.hail).toBe(true)
        expect(getForecast('spring', 2)).toBeUndefined()
    })

    it('ne demande les données qu’une fois, même appelé plusieurs fois', async () => {
        const get = serve(routes)
        await Promise.all([catalog().load(), catalog().load()])
        await catalog().load()
        expect(get.mock.calls.filter(([url]) => url === '/api/v1/towers')).toHaveLength(1)
    })

    it('peut être relancé après une erreur', async () => {
        vi.spyOn(api, 'get').mockRejectedValue(new Error('serveur éteint'))
        await catalog().load()
        expect(catalog().status).toBe('error')

        serve(routes)
        await catalog().load()
        expect(catalog().status).toBe('ready')
    })
})

describe('lecture du catalogue', () => {
    it('refuse de donner une carte avant le chargement', () => {
        expect(() => getMapDef('desert')).toThrow('non chargé')
    })

    it('se rabat sur la première carte quand l’id est inconnu', () => {
        catalog().seed({ towers: [], maps: [mapLayout(), mapLayout({ id: 'spring' })] })
        expect(getMapDef('spring').id).toBe('spring')
        expect(getMapDef('disparue').id).toBe('desert')
    })

    it('n’annonce aucun effet de saison avant le chargement', () => {
        expect(percentOff(getSeasonalRules().fertileGoldFactor)).toBe(0)
        expect(floodWavesLabel()).toBe('—')
    })

    it('annonce les vagues de crue d’après l’intervalle du serveur', () => {
        catalog().seed({ towers: [], maps: [mapLayout()] })
        expect(floodWavesLabel()).toBe('3, 6, 9…')
    })

    it('traduit un multiplicateur en écart, bonus comme malus', () => {
        expect(percentOff(1.25)).toBe(25)
        expect(percentOff(0.45)).toBe(55)
    })
})

describe('stats des tours', () => {
    beforeEach(() => catalog().seed({ towers: [archer, wall], maps: [] }))

    it('borne le niveau demandé aux niveaux existants', () => {
        expect(towerLevel(archer, 0)?.level).toBe(1)
        expect(towerLevel(archer, 9)?.level).toBe(2)
    })

    it('donne la portée du niveau demandé', () => {
        expect(towerRangeAt('ARCHER')).toBe(3)
        expect(towerRangeAt('ARCHER', 2)).toBe(4)
    })

    it('ne donne aucune portée à un mur ni à une tour inconnue', () => {
        expect(towerRangeAt('WALL', 2)).toBe(0)
        expect(towerRangeAt('DRAGON')).toBe(0)
    })
})
