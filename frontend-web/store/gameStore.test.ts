import { beforeEach, describe, expect, it } from 'vitest'
import { useGameStore } from './gameStore'

type Tower = Parameters<ReturnType<typeof useGameStore.getState>['addTower']>[0]

const archer: Tower = {
    id: 't1', type: 'ARCHER', x: 1, y: 0, level: 1, damage: 10, range: 3,
    damageType: 'SINGLE_TARGET', splashRadius: 0, hp: 100, maxHp: 100,
}
const mage: Tower = { ...archer, id: 't2', type: 'MAGE', x: 2 }

const game = {
    gameId: 'g1', castleId: 'c1', status: 'IN_PROGRESS', waveNumber: 4, gold: 100,
    castleHp: 80, castleMaxHp: 100, map: { width: 5, height: 3, towers: [archer] },
}
const goldBonus = { type: 'GOLD', label: 'Trésor', description: 'De l’or' }

const store = () => useGameStore.getState()

describe('gameStore', () => {
    beforeEach(() => {
        useGameStore.setState(useGameStore.getInitialState(), true)
        store().setGame(game)
    })

    it('ajoute la tour posée à celles de la carte', () => {
        store().addTower(mage)
        expect(store().map?.towers).toEqual([archer, mage])
    })

    it('remplace seulement la tour améliorée', () => {
        store().addTower(mage)
        const upgraded = { ...archer, level: 2, damage: 18 }
        store().upgradeTower(upgraded)
        expect(store().map?.towers).toEqual([upgraded, mage])
    })

    it('n’affiche jamais un or négatif', () => {
        store().spendGold(150)
        expect(store().gold).toBe(0)
    })

    it('ajoute l’or gagné et ouvre le choix de bonus en fin de vague', () => {
        store().applyWaveResult({
            waveNumber: 5, goldEarned: 40, castleHp: 60, castleMaxHp: 100,
            gameStatus: 'IN_PROGRESS', awaitingBonusChoice: true, availableBonuses: [goldBonus],
        })
        expect(store()).toMatchObject({
            waveNumber: 5, gold: 140, castleHp: 60, awaitingBonusChoice: true, availableBonuses: [goldBonus],
        })
    })

    it('referme le choix de bonus avec les valeurs du serveur', () => {
        store().setGame({ ...game, awaitingBonusChoice: true, availableBonuses: [goldBonus] })
        store().applyBonusChoice({ gold: 300, castleHp: 100, castleMaxHp: 120 })
        expect(store()).toMatchObject({
            gold: 300, castleHp: 100, castleMaxHp: 120, awaitingBonusChoice: false, availableBonuses: [],
        })
    })

    it('ne garde dans le navigateur que les identifiants de la partie', () => {
        store().setMapId('autumn')
        const saved = JSON.parse(localStorage.getItem('game-storage') ?? '{}')
        expect(saved.state).toEqual({ gameId: 'g1', castleId: 'c1', mapId: 'autumn' })
    })

    it('oublie la partie mais garde la carte choisie après une remise à zéro', () => {
        store().setMapId('autumn')
        store().reset()
        expect(store()).toMatchObject({ gameId: null, map: null, gold: 0, mapId: 'autumn' })
    })
})
