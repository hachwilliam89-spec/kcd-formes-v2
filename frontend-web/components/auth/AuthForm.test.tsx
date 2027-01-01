import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import AuthForm from './AuthForm'

const { handleLogin, handleRegister } = vi.hoisted(() => ({ handleLogin: vi.fn(), handleRegister: vi.fn() }))

vi.mock('@/hooks/useAuth', () => ({ useAuth: () => ({ handleLogin, handleRegister }) }))
// jsdom n'a pas de Web Audio.
vi.mock('@/lib/audio', () => ({ audio: { music: vi.fn(), resume: vi.fn(), play: vi.fn() } }))

describe('AuthForm', () => {
    beforeEach(() => {
        handleLogin.mockReset()
        handleRegister.mockReset()
    })

    async function submitLogin() {
        const user = userEvent.setup()
        render(<AuthForm />)
        await user.click(screen.getByRole('button', { name: 'Se connecter' }))
        await user.type(screen.getByLabelText('Nom d\'utilisateur'), 'kim')
        await user.type(screen.getByLabelText('Mot de passe'), 'motdepasse')
        await user.click(screen.getByRole('button', { name: 'Entrer dans le royaume' }))
    }

    it('connecte avec les identifiants saisis', async () => {
        await submitLogin()
        expect(handleLogin).toHaveBeenCalledExactlyOnceWith('kim', 'motdepasse')
        expect(screen.queryByRole('alert')).toBeNull()
    })

    it('inscrit avec l’email en plus', async () => {
        const user = userEvent.setup()
        render(<AuthForm />)
        await user.click(screen.getByRole('button', { name: 'S’inscrire' }))
        await user.type(screen.getByLabelText('Nom d\'utilisateur'), 'kim')
        await user.type(screen.getByLabelText('Email'), 'kim@exemple.fr')
        await user.type(screen.getByLabelText('Mot de passe'), 'motdepasse')
        await user.click(screen.getByRole('button', { name: 'Créer mon compte' }))
        expect(handleRegister).toHaveBeenCalledExactlyOnceWith('kim', 'kim@exemple.fr', 'motdepasse')
    })

    it('dit à l’inscription seulement qu’un vrai e-mail est inutile et que le mot de passe ne se récupère pas', async () => {
        const user = userEvent.setup()
        render(<AuthForm />)
        await user.click(screen.getByRole('button', { name: 'S’inscrire' }))
        expect(screen.getByText('Pas besoin d’un vrai e-mail : une adresse inventée suffit.')).toBeTruthy()
        expect(screen.getByText('Ton compte garde ton classement.')).toBeTruthy()
        expect(screen.getByText(/il ne peut pas être récupéré/)).toBeTruthy()
        await user.click(screen.getByRole('button', { name: 'Se connecter' }))
        expect(screen.queryByText(/adresse inventée/)).toBeNull()
        expect(screen.queryByText(/récupéré/)).toBeNull()
    })

    it('change d’onglet sans replier le formulaire ni perdre le pseudo', async () => {
        const user = userEvent.setup()
        render(<AuthForm />)
        await user.click(screen.getByRole('button', { name: 'Se connecter' }))
        const field = screen.getByLabelText<HTMLInputElement>("Nom d'utilisateur")
        await user.type(field, 'Kim')
        await user.click(screen.getByRole('button', { name: 'S’inscrire' }))
        expect(screen.getByLabelText('Email')).toBeTruthy()
        expect(field.value).toBe('Kim')
    })

    const refused = (status: number, error?: string) => ({ response: { status, data: { error } } })

    it.each([
        ['refus du serveur, affiché tel quel', refused(400, 'Identifiants incorrects.'), 'Identifiants incorrects.'],
        ['mot de passe trop court', refused(400, 'password: size must be…'), 'Mot de passe invalide (8 caractères minimum).'],
        ['trop d’essais', refused(429), 'Trop d’essais : attends une minute avant de réessayer.'],
        ['serveur éteint', { code: 'ERR_NETWORK' }, 'Serveur injoignable : réessaie dans un instant.'],
    ])('explique l’échec : %s', async (_cas, error, message) => {
        handleLogin.mockRejectedValue(error)
        await submitLogin()
        expect((await screen.findByRole('alert')).textContent).toBe(message)
        // Le formulaire reste utilisable pour réessayer.
        expect(screen.getByRole('button', { name: 'Entrer dans le royaume' })).toHaveProperty('disabled', false)
    })
})

it('permet de replier le formulaire et de le retrouver sans perdre le pseudo', async () => {
    const user = userEvent.setup()
    render(<AuthForm />)
    const login = screen.getByRole('button', { name: 'Se connecter' })
    await user.click(login)
    await user.type(screen.getByLabelText("Nom d'utilisateur"), 'Alix')
    await user.keyboard('{Escape}')
    expect(login.getAttribute('aria-expanded')).toBe('false')
    expect(document.activeElement).toBe(login)
    await user.click(login)
    expect(screen.getByLabelText("Nom d'utilisateur")).toHaveProperty('value', 'Alix')
})
