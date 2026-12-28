import { afterEach, describe, expect, it, vi } from 'vitest'
import { wsBaseUrl } from './ws'

describe('wsBaseUrl', () => {
    afterEach(() => vi.unstubAllEnvs())

    it('vise le backend local quand aucune URL n’est configurée', () => {
        vi.stubEnv('NEXT_PUBLIC_API_URL', undefined)
        expect(wsBaseUrl()).toBe('ws://localhost:8080/ws')
    })

    it('garde une connexion chiffrée quand l’API est en HTTPS', () => {
        vi.stubEnv('NEXT_PUBLIC_API_URL', 'https://api.exemple.fr')
        expect(wsBaseUrl()).toBe('wss://api.exemple.fr/ws')
    })

    it('utilise l’origine de la page quand l’URL est vide (production)', () => {
        vi.stubEnv('NEXT_PUBLIC_API_URL', '')
        expect(wsBaseUrl()).toBe(window.location.origin.replace('http', 'ws') + '/ws')
    })
})
