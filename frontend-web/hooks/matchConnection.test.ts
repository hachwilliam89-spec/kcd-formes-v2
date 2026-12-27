// Ce que la coop et le versus partagent : connexion, salon, chat et reprise après coupure.
import { act, renderHook } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { FakeStompClient } from '@/testing/fakeStompClient'
import { useCoop } from './useCoop'
import { useVersus } from './useVersus'

vi.mock('@stomp/stompjs', () => ({ Client: FakeStompClient }))

const lobby = {
    id: 'm1', code: 'ABCD', status: 'LOBBY', mode: 'COOP', maxPlayers: 2, canStart: false,
    players: [{ playerId: 'p1', username: 'kim', ready: false, connected: true }],
}

type MatchConnection = ReturnType<typeof useCoop> | ReturnType<typeof useVersus>

const modes: { mode: string; useMatch: () => MatchConnection; gameChannel: string }[] = [
    { mode: 'COOP', useMatch: () => useCoop(), gameChannel: '/topic/match/m1/state' },
    { mode: 'VERSUS', useMatch: () => useVersus('p1'), gameChannel: '/topic/match/m1/player/p1' },
]

describe.each(modes)('connexion à un match $mode', ({ mode, useMatch, gameChannel }) => {
    beforeEach(() => {
        vi.useFakeTimers()
        FakeStompClient.instances = []
        localStorage.setItem('token', 'jeton')
    })
    afterEach(() => { vi.useRealTimers() })

    function connect() {
        const hook = renderHook(useMatch)
        act(() => hook.result.current.actions.connect())
        act(() => FakeStompClient.last.acceptConnection())
        return { hook, server: FakeStompClient.last }
    }

    function joinLobby() {
        const session = connect()
        act(() => session.server.receive('/user/queue/match', lobby))
        return session
    }

    /** Une reprise forcée passe par deactivate (coop) ou forceDisconnect (versus). */
    const forcedReconnections = (server: FakeStompClient) => server.deactivations + server.forcedDisconnections

    it('demande de se connecter quand il n’y a pas de session', () => {
        localStorage.removeItem('token')
        const { result } = renderHook(useMatch)
        act(() => result.current.actions.connect())
        expect(result.current.error).toBe('Connecte-toi d’abord.')
        expect(FakeStompClient.instances).toHaveLength(0)
    })

    it('ouvre une seule connexion, authentifiée par le jeton', () => {
        const { hook, server } = connect()
        act(() => hook.result.current.actions.connect())
        expect(FakeStompClient.instances).toHaveLength(1)
        expect(server.config.connectHeaders).toEqual({ Authorization: 'Bearer jeton' })
        expect(hook.result.current.connected).toBe(true)
    })

    it('crée un match du bon mode, sur la carte choisie', () => {
        const { hook, server } = connect()
        hook.result.current.actions.create('autumn')
        expect(server.published).toEqual([{ destination: '/app/match/create', body: { mode, mapId: 'autumn' } }])
    })

    it('rejoint un salon même si le code est saisi en minuscules avec des espaces', () => {
        const { hook, server } = connect()
        hook.result.current.actions.join(' abcd ')
        expect(server.published).toEqual([{ destination: '/app/match/join', body: { code: 'ABCD' } }])
    })

    it('n’envoie aucune action de jeu hors d’un match', () => {
        const { hook, server } = connect()
        act(() => {
            hook.result.current.actions.setReady(true)
            hook.result.current.actions.start()
            hook.result.current.actions.placeTower('ARCHER', 1, 2)
            hook.result.current.actions.sendChat('bonjour')
        })
        expect(server.published).toEqual([])
    })

    it('suit le salon rejoint et y envoie ses intentions', () => {
        const { hook, server } = joinLobby()
        act(() => server.receive('/topic/match/m1', { ...lobby, canStart: true }))
        expect(hook.result.current.match?.canStart).toBe(true)

        act(() => hook.result.current.actions.placeTower('ARCHER', 1, 2))
        expect(server.published).toEqual([
            { destination: '/app/match/m1/tower', body: { type: 'ARCHER', x: 1, y: 2 } },
        ])
    })

    it('affiche un refus du serveur, puis l’efface à la tentative suivante', () => {
        const { hook, server } = joinLobby()
        act(() => server.receive('/user/queue/errors', { error: 'Or insuffisant' }))
        expect(hook.result.current.error).toBe('Or insuffisant')
        act(() => hook.result.current.actions.placeTower('ARCHER', 1, 2))
        expect(hook.result.current.error).toBeNull()
    })

    it('garde les 100 derniers messages du chat', () => {
        const { hook, server } = joinLobby()
        act(() => {
            for (let i = 1; i <= 101; i++) {
                server.receive('/topic/match/m1/chat', { senderId: 'p2', username: 'alex', text: `n°${i}`, ts: i })
            }
        })
        expect(hook.result.current.chat).toHaveLength(100)
        expect(hook.result.current.chat[0].text).toBe('n°2')
    })

    it('reprend le match en cours après une coupure', () => {
        const { hook, server } = joinLobby()
        act(() => server.dropConnection())
        expect(hook.result.current.connected).toBe(false)

        act(() => server.acceptConnection())
        expect(hook.result.current.connected).toBe(true)
        expect([...server.subscriptions.keys()]).toEqual(
            expect.arrayContaining(['/topic/match/m1', '/topic/match/m1/chat', gameChannel]))
    })

    it('force une reconnexion quand la partie tourne mais que plus rien n’arrive', () => {
        const { server } = joinLobby()
        act(() => server.receive(gameChannel, { status: 'RUNNING' }))
        act(() => vi.advanceTimersByTime(4000))
        expect(forcedReconnections(server)).toBe(0)
        act(() => vi.advanceTimersByTime(2000))
        expect(forcedReconnections(server)).toBe(1)
    })

    it('ne force rien tant que la partie n’a pas commencé', () => {
        const { server } = joinLobby()
        act(() => vi.advanceTimersByTime(60_000))
        expect(forcedReconnections(server)).toBe(0)
    })

    it('prévient le serveur et oublie le match en quittant', () => {
        const { hook, server } = joinLobby()
        act(() => hook.result.current.actions.leave())
        expect(server.published).toEqual([{ destination: '/app/match/m1/leave', body: {} }])
        expect(hook.result.current.match).toBeNull()
        expect(server.subscriptions.has(gameChannel)).toBe(false)
    })

    it('surveille aussi le match suivant après avoir quitté un salon', () => {
        const { hook, server } = joinLobby()
        act(() => hook.result.current.actions.leave())
        act(() => server.receive('/user/queue/match', lobby))
        act(() => server.receive(gameChannel, { status: 'RUNNING' }))
        act(() => vi.advanceTimersByTime(6000))
        expect(forcedReconnections(server)).toBe(1)
    })

    it('laisse quitter pendant une coupure et prévient le serveur une fois reconnecté', () => {
        const { hook, server } = joinLobby()
        act(() => server.dropConnection())
        act(() => hook.result.current.actions.leave())
        expect(hook.result.current.match).toBeNull()

        act(() => server.acceptConnection())
        expect(server.published).toEqual([{ destination: '/app/match/m1/leave', body: {} }])
        expect(server.subscriptions.has(gameChannel)).toBe(false)

        // Une coupure suivante ne renvoie pas le départ.
        act(() => server.dropConnection())
        act(() => server.acceptConnection())
        expect(server.published).toHaveLength(1)
    })

    it('coupe la connexion et la surveillance en quittant la page', () => {
        const { hook, server } = joinLobby()
        act(() => server.receive(gameChannel, { status: 'RUNNING' }))
        act(() => hook.result.current.actions.disconnect())
        expect(server.deactivations).toBe(1)
        expect(vi.getTimerCount()).toBe(0)
    })
})
