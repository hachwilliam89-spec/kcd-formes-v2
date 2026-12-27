import { act, renderHook } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import api from '@/lib/api'
import { useAuthStore } from '@/store/authStore'
import { useGameStore } from '@/store/gameStore'
import { useGame } from './useGame'

vi.mock('next/navigation', () => ({ useRouter: () => ({ push: vi.fn() }) }))

const archer = { id: 't1', type: 'ARCHER', x: 1, y: 0, level: 1, hp: 40, maxHp: 100 }
const game = {
    gameId: 'g1', castleId: 'c1', status: 'IN_PROGRESS', waveNumber: 5, gold: 100,
    castleHp: 80, castleMaxHp: 100, map: { width: 5, height: 3, towers: [archer] },
}

const setup = () => renderHook(() => useGame()).result

describe('useGame', () => {
    beforeEach(() => {
        useAuthStore.setState({ player: { playerId: 'p1', username: 'kim' } })
        useGameStore.setState(useGameStore.getInitialState(), true)
    })

    it('crée une partie sur la carte choisie et la retient', async () => {
        const post = vi.spyOn(api, 'post').mockResolvedValue({ data: game })
        const hook = setup()
        await act(() => hook.current.createGame('autumn'))
        expect(post).toHaveBeenCalledWith('/api/v1/games', { castleName: 'Château de kim', mapId: 'autumn' })
        expect(hook.current).toMatchObject({ gameId: 'g1', mapId: 'autumn', gold: 100 })
    })

    it('n’appelle pas le serveur sans partie en cours', async () => {
        const post = vi.spyOn(api, 'post')
        await expect(setup().current.startWave()).rejects.toThrow('Aucune partie en cours')
        expect(post).not.toHaveBeenCalled()
    })

    describe('pendant une partie', () => {
        beforeEach(() => useGameStore.getState().setGame(game as never))

        it('pose la tour renvoyée par le serveur et la fait payer', async () => {
            const mage = { ...archer, id: 't2', type: 'MAGE' }
            vi.spyOn(api, 'post').mockResolvedValue({ data: mage })
            const hook = setup()
            await act(() => hook.current.placeTower('MAGE', 2, 0, 70))
            expect(hook.current.map?.towers).toEqual([archer, mage])
            expect(hook.current.gold).toBe(30)
        })

        it('ne change rien quand le serveur refuse la pose', async () => {
            vi.spyOn(api, 'post').mockRejectedValue(new Error('case occupée'))
            const hook = setup()
            await expect(hook.current.placeTower('MAGE', 1, 0, 70)).rejects.toThrow('case occupée')
            expect(hook.current.map?.towers).toEqual([archer])
            expect(hook.current.gold).toBe(100)
        })

        it('change la cible d’une tour gratuitement', async () => {
            vi.spyOn(api, 'post').mockResolvedValue({ data: { ...archer, targetingMode: 'FIRST' } })
            const hook = setup()
            await act(() => hook.current.setTargetingMode('t1', 'FIRST'))
            expect(hook.current.map?.towers[0].targetingMode).toBe('FIRST')
            expect(hook.current.gold).toBe(100)
        })

        it('recharge les tours après un bonus, qui a pu les réparer', async () => {
            const repaired = { ...archer, hp: 100 }
            vi.spyOn(api, 'post').mockResolvedValue({ data: { gold: 100, castleHp: 80, castleMaxHp: 100 } })
            vi.spyOn(api, 'get').mockResolvedValue({ data: { ...game, map: { ...game.map, towers: [repaired] } } })
            const hook = setup()
            await act(() => hook.current.chooseBonus('TOWER_REPAIR'))
            expect(hook.current.map?.towers).toEqual([repaired])
        })

        it('oublie une partie qui n’existe plus sur le serveur', async () => {
            vi.spyOn(api, 'get').mockRejectedValue(new Error('introuvable'))
            const hook = setup()
            const resumed = await act(() => hook.current.resumeGame())
            expect(resumed).toBeNull()
            expect(hook.current.gameId).toBeNull()
        })
    })
})
