import { afterEach, describe, expect, it, vi } from 'vitest'
import { NextRequest } from 'next/server'
import { proxy } from './proxy'

const MAC = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36'
const WINDOWS = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:146.0) Gecko/20100101 Firefox/146.0'
const LINUX = 'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36'
const IPHONE = 'Mozilla/5.0 (iPhone; CPU iPhone OS 19_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/19.0 Mobile/15E148 Safari/604.1'
const ANDROID = 'Mozilla/5.0 (Linux; Android 16; Pixel 9) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36'
const TABLETTE_ANDROID = 'Mozilla/5.0 (Linux; Android 16; SM-X710) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Safari/537.36'
const LINKEDIN = 'LinkedInBot/1.0 (compatible; Mozilla/5.0; Apache-HttpClient +http://www.linkedin.com)'
const GOOGLE = 'Mozilla/5.0 AppleWebKit/537.36 (KHTML, like Gecko; compatible; Googlebot/2.1; +http://www.google.com/bot.html) Chrome/143.0.0.0 Safari/537.36'

function visiter(navigateur: string, chemin = '/', cookie = '') {
    return proxy(new NextRequest(`https://kcd-formes.fr${chemin}`, { headers: { 'user-agent': navigateur, cookie } }))
}

const destination = (reponse: Response) => reponse.headers.get('location')

describe('Version du jeu servie', () => {
    afterEach(() => vi.unstubAllEnvs())

    it('garde Phaser pour tout le monde tant que Godot n’est pas activé', () => {
        vi.stubEnv('JEU_ORDINATEUR', undefined)
        expect(destination(visiter(MAC))).toBeNull()
        vi.stubEnv('JEU_ORDINATEUR', 'phaser')
        expect(destination(visiter(MAC))).toBeNull()
    })

    it.each([['Mac', MAC], ['Windows', WINDOWS], ['Linux', LINUX]])('envoie %s vers Godot', (_nom, navigateur) => {
        vi.stubEnv('JEU_ORDINATEUR', 'godot')
        const reponse = visiter(navigateur)
        expect(reponse.status).toBe(307)
        expect(destination(reponse)).toBe('https://kcd-formes.fr/jouer/')
    })

    it.each([['iPhone', IPHONE], ['Android', ANDROID], ['tablette Android', TABLETTE_ANDROID]])('garde Phaser sur %s', (_nom, navigateur) => {
        vi.stubEnv('JEU_ORDINATEUR', 'godot')
        expect(destination(visiter(navigateur))).toBeNull()
    })

    it.each([['LinkedIn', LINKEDIN], ['Google', GOOGLE]])('laisse la page d’accueil et son aperçu à %s', (_nom, robot) => {
        vi.stubEnv('JEU_ORDINATEUR', 'godot')
        expect(destination(visiter(robot))).toBeNull()
    })

    it('retient la version classique demandée, le temps de la session', () => {
        vi.stubEnv('JEU_ORDINATEUR', 'godot')
        const reponse = visiter(MAC, '/?version=phaser')
        expect(destination(reponse)).toBeNull()
        const cookie = reponse.headers.get('set-cookie') ?? ''
        expect(cookie).toContain('version_jeu=phaser')
        expect(cookie).not.toMatch(/expires|max-age/i)
        expect(destination(visiter(MAC, '/game', 'version_jeu=phaser'))).toBeNull()
    })

    it('permet de revenir à Godot après la version classique', () => {
        vi.stubEnv('JEU_ORDINATEUR', 'godot')
        const reponse = visiter(MAC, '/?version=godot', 'version_jeu=phaser')
        expect(destination(reponse)).toBe('https://kcd-formes.fr/jouer/')
        expect(reponse.headers.get('set-cookie')).toMatch(/version_jeu=;.*(1970|max-age=0)/i)
    })

    it('fait patienter pendant le redémarrage du jeu, sans redirection que le navigateur retiendrait', async () => {
        for (const chemin of ['/jouer', '/jouer/', '/jouer/index.wasm']) {
            const reponse = visiter(MAC, chemin)
            expect(reponse.status).toBe(503)
            expect(reponse.headers.get('cache-control')).toBe('no-store')
            expect(await reponse.text()).toContain('/?version=phaser')
        }
    })
})

it.each(['/game', '/coop', '/versus'])('exclut la partie %s des résultats de recherche', chemin => {
    expect(visiter(IPHONE, chemin).headers.get('X-Robots-Tag')).toBe('noindex')
})
