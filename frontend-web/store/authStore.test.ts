import { beforeEach, describe, expect, it } from 'vitest'
import { useAuthStore } from './authStore'

const kim = { playerId: 'p1', username: 'kim' }

describe('authStore', () => {
    beforeEach(() => {
        useAuthStore.setState(useAuthStore.getInitialState(), true)
        useAuthStore.getState().setAuth('jeton', kim)
    })

    it('garde le jeton là où l’API et le temps réel le lisent', () => {
        expect(localStorage.getItem('token')).toBe('jeton')
        expect(useAuthStore.getState()).toMatchObject({ isAuthenticated: true, player: kim })
    })

    it('efface la session à la déconnexion', () => {
        useAuthStore.getState().logout()
        expect(localStorage.getItem('token')).toBeNull()
        expect(useAuthStore.getState()).toMatchObject({ isAuthenticated: false, player: null, token: null })
    })

    it('retrouve la session après un rechargement de page', async () => {
        const saved = localStorage.getItem('auth-storage')!
        useAuthStore.setState(useAuthStore.getInitialState(), true)
        localStorage.setItem('auth-storage', saved)

        await useAuthStore.persist.rehydrate()

        expect(useAuthStore.getState()).toMatchObject({ isAuthenticated: true, player: kim, hasHydrated: true })
    })

    it('n’enregistre pas l’indicateur de relecture, qui serait faux au prochain chargement', () => {
        useAuthStore.getState().setHasHydrated(true)
        const saved = JSON.parse(localStorage.getItem('auth-storage') ?? '{}')
        expect(saved.state).not.toHaveProperty('hasHydrated')
    })
})
