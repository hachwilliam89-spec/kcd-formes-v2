import { AxiosError, type InternalAxiosRequestConfig } from 'axios'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import api from './api'

const realAdapter = api.defaults.adapter

/** Répond à la place du serveur et garde la dernière requête envoyée. */
function serverAnswers(status: number) {
    const sent: { request?: InternalAxiosRequestConfig } = {}
    api.defaults.adapter = async (config) => {
        sent.request = config
        const response = { status, statusText: '', data: {}, headers: {}, config }
        if (status >= 400) throw new AxiosError('refus', undefined, config, null, response)
        return response
    }
    return sent
}

describe('api', () => {
    beforeEach(() => {
        // jsdom ne sait pas changer de page : il signale la redirection sur console.error.
        vi.spyOn(console, 'error').mockImplementation(() => {})
    })
    afterEach(() => { api.defaults.adapter = realAdapter })

    it('joint le jeton de session aux requêtes', async () => {
        localStorage.setItem('token', 'jeton')
        const sent = serverAnswers(200)
        await api.get('/api/v1/players/me')
        expect(sent.request?.headers.Authorization).toBe('Bearer jeton')
    })

    it('n’envoie pas d’en-tête d’autorisation sans session', async () => {
        const sent = serverAnswers(200)
        await api.get('/api/v1/towers')
        expect(sent.request?.headers.Authorization).toBeUndefined()
    })

    it('oublie le jeton quand le serveur répond 401', async () => {
        localStorage.setItem('token', 'expiré')
        serverAnswers(401)
        await expect(api.get('/api/v1/players/me')).rejects.toThrow('refus')
        expect(localStorage.getItem('token')).toBeNull()
    })

    it('garde la session sur une autre erreur', async () => {
        localStorage.setItem('token', 'jeton')
        serverAnswers(500)
        await expect(api.get('/api/v1/players/me')).rejects.toThrow('refus')
        expect(localStorage.getItem('token')).toBe('jeton')
    })
})
