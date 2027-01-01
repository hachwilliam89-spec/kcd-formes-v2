import { renderHook } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { useAuthStore } from '@/store/authStore'
import { useGameStore } from '@/store/gameStore'
import { useAuth } from './useAuth'

const { push, post } = vi.hoisted(() => ({ push: vi.fn(), post: vi.fn() }))
vi.mock('next/navigation', () => ({ useRouter: () => ({ push }) }))
vi.mock('@/lib/api', () => ({ default: { post } }))

const session = (guest: boolean) => ({ token: 'jeton', playerId: 'p1', username: guest ? 'Invité-1' : 'kim', guest })

describe('jouer sans compte', () => {
    beforeEach(() => {
        push.mockReset()
        post.mockReset()
        useAuthStore.getState().logout()
        useGameStore.getState().reset()
    })

    it('ouvre une session d’invité et une survie, puis va droit au jeu', async () => {
        useGameStore.setState({ gameId: 'partie-d-un-ancien-compte' })
        post.mockImplementation(async (path: string) => path === '/api/v1/auth/guest'
            ? { data: session(true) }
            : { data: { gameId: 'nouvelle', castleId: 'c', status: 'IN_PROGRESS', map: { width: 1, height: 1, towers: [] } } })

        await renderHook(() => useAuth()).result.current.handleGuest()

        expect(useAuthStore.getState().player).toEqual({ playerId: 'p1', username: 'Invité-1', guest: true })
        expect(useGameStore.getState().gameId).toBe('nouvelle')
        expect(post).toHaveBeenLastCalledWith('/api/v1/games', { castleName: 'Château de Invité-1', mapId: 'desert' })
        expect(push).toHaveBeenCalledExactlyOnceWith('/game')
    })

    const asGuest = () => useAuthStore.getState().setAuth('jeton', { playerId: 'p1', username: 'Invité-1', guest: true })

    it('un invité qui s’inscrit garde son joueur et sa partie', async () => {
        asGuest()
        useGameStore.setState({ gameId: 'en-cours' })
        post.mockResolvedValue({ status: 200, data: session(false) })

        await renderHook(() => useAuth()).result.current.handleRegister('kim', 'k@exemple.fr', 'motdepasse')

        expect(post.mock.calls.map(call => call[0])).toEqual(['/api/v1/auth/guest/account'])
        expect(useAuthStore.getState().player?.guest).toBeFalsy()
        expect(useGameStore.getState().gameId).toBe('en-cours')
    })

    it('une session d’invité expirée n’empêche pas l’inscription', async () => {
        asGuest()
        post.mockResolvedValueOnce({ status: 401 }).mockResolvedValueOnce({ status: 201, data: session(false) })

        await renderHook(() => useAuth()).result.current.handleRegister('kim', 'k@exemple.fr', 'motdepasse')

        expect(post.mock.calls.map(call => call[0])).toEqual(['/api/v1/auth/guest/account', '/api/v1/auth/register'])
    })
})
