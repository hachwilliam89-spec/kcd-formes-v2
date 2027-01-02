import { render, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'
import HomePage from './page'

vi.mock('@/components/home/WarMap', () => ({ default: () => null }))
vi.mock('@/components/auth/AuthForm', () => ({ default: () => null }))
vi.mock('@/components/game/AudioControls', () => ({ default: () => null }))
vi.mock('@/lib/audio', () => ({ audio: { play: vi.fn() } }))

describe('Accueil', () => {
    afterEach(() => vi.unstubAllEnvs())

    it('invite à jouer sur ordinateur quand les ordinateurs ouvrent Godot', () => {
        vi.stubEnv('JEU_ORDINATEUR', 'godot')
        render(<HomePage />)
        expect(screen.getByRole('button', { name: /sur ordinateur/i })).toBeTruthy()
    })

    it('n’annonce rien après un retour à Phaser sur ordinateur', () => {
        vi.stubEnv('JEU_ORDINATEUR', 'phaser')
        render(<HomePage />)
        expect(screen.queryByRole('button', { name: /sur ordinateur/i })).toBeNull()
    })
})

it('présente le jeu et ses modes sans exécuter le moteur', () => {
    const { container } = render(<HomePage />)
    const donnees = JSON.parse(container.querySelector('script[type="application/ld+json"]')?.textContent ?? '{}')
    expect(donnees['@type']).toBe('VideoGame')
    expect(donnees.url).toBe('https://kcd-formes.fr/')
    expect(donnees.isAccessibleForFree).toBe(true)
    expect(screen.getByText(/tower defense/i)).toBeTruthy()
})
