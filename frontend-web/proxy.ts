import { NextResponse, type NextRequest } from 'next/server'

const COOKIE_VERSION = 'version_jeu'

// Les robots (aperçus de liens, moteurs de recherche) n'annoncent aucun de ces systèmes :
// ils gardent la page d'accueil, qui porte le titre et l'image de partage.
const SYSTEMES_ORDINATEUR = /Windows NT|Macintosh|X11/
const MOBILE = /Mobi|Android/

function estUnOrdinateur(navigateur: string): boolean {
    return SYSTEMES_ORDINATEUR.test(navigateur) && !MOBILE.test(navigateur)
}

const PAGE_ATTENTE = `<!DOCTYPE html>
<html lang="fr"><head><meta charset="utf-8"><meta http-equiv="refresh" content="3"><title>War Seasons</title></head>
<body style="display:grid;place-content:center;height:100vh;margin:0;text-align:center;background:#0d1420;color:#f2e4c0;font:600 16px/1.5 Georgia,serif">
<p>Le royaume se prépare, le jeu revient dans quelques secondes…</p>
<a style="color:inherit" href="/?version=phaser">Jouer à la version classique</a>
</body></html>`

/**
 * Le jeu Godot a son propre conteneur : ces adresses n'arrivent ici que pendant son
 * redémarrage, à chaque déploiement.
 */
function fairePatienter(): NextResponse {
    return new NextResponse(PAGE_ATTENTE, {
        status: 503,
        headers: { 'Content-Type': 'text/html; charset=utf-8', 'Cache-Control': 'no-store', 'Retry-After': '3' },
    })
}

/**
 * Pendant la transition (ADR 0001), les ordinateurs jouent à la version Godot servie
 * sous /jouer/ et les téléphones gardent Phaser. JEU_ORDINATEUR est lue à chaque
 * requête : revenir à Phaser ne demande pas de reconstruire le site.
 */
export function proxy(requete: NextRequest): NextResponse {
    if (/^\/jouer(\/|$)/.test(requete.nextUrl.pathname)) return fairePatienter()

    const page = NextResponse.next()
    // Les parties restent accessibles par leur lien mais ne sont pas des pages publiques à indexer.
    if (requete.nextUrl.pathname !== '/') page.headers.set('X-Robots-Tag', 'noindex')

    const versionDemandee = requete.nextUrl.searchParams.get('version')
    if (versionDemandee === 'phaser') {
        page.cookies.set(COOKIE_VERSION, 'phaser', { path: '/', sameSite: 'lax' })
        return page
    }

    const godotActif = process.env.JEU_ORDINATEUR === 'godot'
    const prefereLaVersionClassique = versionDemandee !== 'godot' && requete.cookies.get(COOKIE_VERSION)?.value === 'phaser'
    if (!godotActif || prefereLaVersionClassique || !estUnOrdinateur(requete.headers.get('user-agent') ?? '')) {
        return page
    }

    const reponse = NextResponse.redirect(new URL('/jouer/', requete.url))
    reponse.headers.set('Cache-Control', 'no-store')
    reponse.cookies.delete(COOKIE_VERSION)
    return reponse
}

export const config = { matcher: ['/', '/game', '/coop', '/versus', '/jouer/:chemin*'] }
