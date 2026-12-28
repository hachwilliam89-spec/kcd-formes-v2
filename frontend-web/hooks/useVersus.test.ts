import { act, renderHook } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { FakeStompClient } from '@/testing/fakeStompClient'
import { useVersus } from './useVersus'

vi.mock('@stomp/stompjs', () => ({ Client: FakeStompClient }))

const board = {
    tick: 1, wave: 3, gold: 120, castleHp: 90, castleMaxHp: 100, pendingBonuses: 1,
    status: 'RUNNING', enemies: [], towers: [], shots: [],
}
const view = {
    status: 'RUNNING', winnerId: null, board, income: 15, score: 200, defeated: false,
    opponent: {
        playerId: 'p2', username: 'alex', wave: 3, gold: 50, castleHp: 70, castleMaxHp: 100,
        score: 180, defeated: false, enemies: [{ x: 1, y: 1, type: 'ORC' }], towers: [],
    },
}

describe('useVersus', () => {
    beforeEach(() => {
        FakeStompClient.instances = []
        localStorage.setItem('token', 'jeton')
    })

    function playMatch() {
        const { result, unmount } = renderHook(() => useVersus('p1'))
        act(() => result.current.actions.connect())
        const server = FakeStompClient.last
        act(() => server.acceptConnection())
        act(() => server.receive('/user/queue/match', { id: 'm1', status: 'RUNNING', players: [] }))
        const receiveView = (v: object) => act(() => server.receive('/topic/match/m1/player/p1', v))
        const leavePage = () => { act(() => result.current.actions.disconnect()); unmount() }
        return { result, server, receiveView, leavePage }
    }

    it('sépare mon plateau du résumé de l’adversaire', () => {
        const { result, receiveView, leavePage } = playMatch()
        const draw = vi.fn()
        result.current.actions.setSnapshotHandler(draw)
        receiveView(view)

        expect(draw).toHaveBeenCalledExactlyOnceWith(board)
        expect(result.current.myHud).toMatchObject({ gold: 120, castleHp: 90, income: 15, pendingBonuses: 1 })
        expect(result.current.oppHud).toMatchObject({ username: 'alex', castleHp: 70, enemies: [{ type: 'ORC' }] })
        leavePage()
    })

    it('retient le vainqueur annoncé', () => {
        const { result, receiveView, leavePage } = playMatch()
        receiveView(view)
        expect(result.current.winnerId).toBeNull()
        receiveView({ ...view, status: 'FINISHED', winnerId: 'p1' })
        expect(result.current.winnerId).toBe('p1')
        expect(result.current.match?.status).toBe('FINISHED')
        leavePage()
    })

    it('envoie des ennemis à l’adversaire', () => {
        const { result, server, leavePage } = playMatch()
        act(() => result.current.actions.sendCreep('ORC'))
        expect(server.published).toEqual([{ destination: '/app/match/m1/send', body: { type: 'ORC' } }])
        leavePage()
    })
})
