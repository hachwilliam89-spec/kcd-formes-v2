'use client'

import Link from 'next/link'
import { useEffect, useRef, useState } from 'react'
import { useAuth } from '@/hooks/useAuth'
import { useAuthStore } from '@/store/authStore'
import { navigateCommands } from '../home/WarMap'
import { audio } from '@/lib/audio'

type Mode = 'login' | 'register'

// Durée du déroulé de l'étendard (même valeur que .ws-standard-body dans globals.css).
const UNFURL_MS = 450

// Message lisible depuis une erreur axios. Le backend renvoie { error: "..." } :
// ses refus (compte déjà pris, identifiants…) s'affichent tels quels ; seuls les
// champs mal remplis, signalés par « champ: motif », sont reformulés ici.
function readError(err: unknown): string {
    const e = err as { response?: { status?: number; data?: { error?: string } }; message?: string; code?: string }
    if (e?.code === 'ERR_NETWORK') return 'Serveur injoignable : réessaie dans un instant.'
    // Limite posée par le proxy (docker-compose.prod.yml), qui répond sans JSON.
    if (e?.response?.status === 429) return 'Trop d’essais : attends une minute avant de réessayer.'
    const raw = e?.response?.data?.error
    if (raw) {
        if (/\bpassword:/.test(raw)) return 'Mot de passe invalide (8 caractères minimum).'
        if (/\bemail:/.test(raw)) return 'Adresse email invalide.'
        if (/\busername:/.test(raw)) return 'Nom d’utilisateur invalide (3 caractères minimum).'
        return raw
    }
    return e?.message ?? 'Une erreur est survenue'
}

/** Le formulaire reste déployé quand on change d’onglet. */
export default function AuthForm() {
    const { handleLogin, handleRegister, handleGuest } = useAuth()
    const isGuest = useAuthStore(state => state.player?.guest === true)

    const [mode, setMode] = useState<Mode>('login')
    const [open, setOpen] = useState(false)
    const [username, setUsername] = useState('')
    const [email, setEmail] = useState('')
    const [password, setPassword] = useState('')
    const [error, setError] = useState<string | null>(null)
    const [loading, setLoading] = useState(false)
    const opener = useRef<HTMLButtonElement | null>(null)
    const firstField = useRef<HTMLInputElement>(null)
    const form = useRef<HTMLFormElement>(null)

    // Musique du menu : démarrée au 1er geste de l'utilisateur (les navigateurs
    // bloquent l'audio avant une interaction). La page de jeu bascule ensuite sur
    // la musique de combat. No-op si le fichier n'est pas présent.
    useEffect(() => {
        audio.music('menu') // si le contexte est déjà débloqué (retour depuis le jeu)
        const start = () => { audio.resume(); audio.music('menu') } // 1er chargement : au 1er geste
        window.addEventListener('pointerdown', start, { once: true })
        return () => window.removeEventListener('pointerdown', start)
    }, [])

    // Une fois déroulé, le curseur va dans le premier champ.
    useEffect(() => {
        if (!open) return
        const t = window.setTimeout(() => firstField.current?.focus(), UNFURL_MS)
        return () => window.clearTimeout(t)
    }, [open, mode])

    function close() {
        setOpen(false)
        setError(null)
        setPassword('')
        opener.current?.focus()
    }

    function choose(next: Mode) {
        audio.play('ui_click', { volume: 0.5 })
        // Déjà déroulé sur ce choix : le bouton valide le formulaire.
        if (open && next === mode) { form.current?.requestSubmit(); return }
        setError(null)
        setMode(next)
        setOpen(true)
    }

    async function handleSubmit(e: React.FormEvent) {
        e.preventDefault()
        await send(() => mode === 'login'
            ? handleLogin(username, password)
            : handleRegister(username, email, password))
    }

    async function send(request: () => Promise<void>) {
        setError(null)
        setLoading(true)
        try {
            await request()
        } catch (err: unknown) {
            setError(readError(err))
        } finally {
            setLoading(false)
        }
    }

    const choice = (m: Mode, label: string) => (
        <button
            type="button"
            onClick={event => { opener.current = event.currentTarget; choose(m) }}
            aria-expanded={open && mode === m}
            aria-controls="auth-form"
            disabled={loading}
            className={`kcd-btn ${(open ? mode === m : m === 'login') ? 'kcd-btn--primary' : ''} ws-standard-choice ${open && mode === m ? 'is-active' : ''}`}
        >
            {label}
        </button>
    )

    return (
        <div onKeyDown={event => { if (open && !loading && event.key === 'Escape') close() }} className={`ws-standard font-pixel ${open ? 'is-open' : ''}`}>
            {open && <button type="button" className="royal-close" onClick={close} disabled={loading} aria-label="Replier le formulaire">×</button>}
            <div className="ws-standard-pole" aria-hidden="true" />
            <div className="ws-standard-cloth">
                <div onKeyDown={navigateCommands} className="ws-standard-choices">
                    {choice('login', 'Se connecter')}
                    {choice('register', isGuest ? 'Créer un compte' : 'S’inscrire')}
                    {!open && !isGuest && (
                        <button type="button" disabled={loading} onClick={() => send(handleGuest)}>Essayer sans compte</button>
                    )}
                    {!open && isGuest && <Link href="/game">Continuer à jouer</Link>}
                </div>

                {!open && !isGuest && (
                    <p className="ws-standard-guest" role={error ? 'alert' : undefined}>
                        {error ?? 'Sans compte, ton score n’est pas classé.'}
                    </p>
                )}

                <div className="ws-standard-body">
                    <form ref={form} id="auth-form" onSubmit={handleSubmit} inert={!open} className="ws-standard-form">
                        {mode === 'register' && <p className="ws-standard-hint">{isGuest ? 'Garde ta progression et entre au classement.' : 'Ton compte garde ton classement.'}</p>}
                        <div>
                            <label htmlFor="username" className="ws-standard-label">Nom d&apos;utilisateur</label>
                            <input
                                ref={firstField}
                                id="username"
                                autoComplete="username"
                                value={username}
                                onChange={(e) => setUsername(e.target.value)}
                                placeholder="kim"
                                required
                                minLength={mode === 'register' ? 3 : undefined}
                                className="war-input w-full"
                            />
                            {mode === 'register' && <p className="ws-standard-hint">3 caractères min., unique.</p>}
                        </div>

                        {mode === 'register' && (
                            <div>
                                <label htmlFor="email" className="ws-standard-label">Email</label>
                                <input
                                    id="email"
                                    autoComplete="email"
                                    type="email"
                                    value={email}
                                    onChange={(e) => setEmail(e.target.value)}
                                    placeholder="joueur@exemple.fr"
                                    required
                                    className="war-input w-full"
                                />
                                <p className="ws-standard-hint">Pas besoin d’un vrai e-mail : une adresse inventée suffit.</p>
                            </div>
                        )}

                        <div>
                            <label htmlFor="password" className="ws-standard-label">Mot de passe</label>
                            <input
                                id="password"
                                autoComplete={mode === 'login' ? 'current-password' : 'new-password'}
                                type="password"
                                value={password}
                                onChange={(e) => setPassword(e.target.value)}
                                placeholder="••••••••"
                                required
                                minLength={mode === 'register' ? 8 : undefined}
                                className="war-input w-full"
                            />
                            {mode === 'register' && <p className="ws-standard-hint">8 caractères minimum. Retiens-le bien : il ne peut pas être récupéré.</p>}
                        </div>

                        {open && error && <p role="alert" className="ws-standard-error">{error}</p>}

                        <button type="submit" disabled={loading} className="kcd-btn kcd-btn--primary ws-standard-submit">
                            {loading ? 'Chargement…' : mode === 'login' ? 'Entrer dans le royaume' : 'Créer mon compte'}
                        </button>
                    </form>
                </div>
            </div>
            <div className="ws-standard-tail" aria-hidden="true" />
        </div>
    )
}
