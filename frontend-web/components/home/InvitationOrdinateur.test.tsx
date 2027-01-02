import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import InvitationOrdinateur from './InvitationOrdinateur'

vi.mock('@/lib/audio', () => ({ audio: { play: vi.fn() } }))

describe('InvitationOrdinateur', () => {
    beforeEach(() => {
        // jsdom ne sait pas ouvrir une fenêtre modale.
        HTMLDialogElement.prototype.showModal = vi.fn(function (this: HTMLDialogElement) { this.open = true })
        HTMLDialogElement.prototype.close = vi.fn()
    })

    afterEach(() => {
        Reflect.deleteProperty(navigator, 'share')
    })

    async function ouvrir() {
        const user = userEvent.setup()
        render(<InvitationOrdinateur />)
        await user.click(screen.getByRole('button', { name: /version principale/i }))
        return user
    }

    function permettreLePartage(share: () => Promise<void>) {
        Object.defineProperty(navigator, 'share', { configurable: true, value: share })
    }

    it('annonce la version ordinateur sans ouvrir de fenêtre', () => {
        render(<InvitationOrdinateur />)
        expect(screen.getByRole('button', { name: /version principale.*sur ordinateur/i })).toBeTruthy()
        expect(screen.queryByRole('dialog')).toBeNull()
    })

    it('montre le jeu en grand, puis laisse revenir à l’accueil', async () => {
        const user = await ouvrir()
        expect(screen.getByRole('img', { name: /Solkar/ })).toBeTruthy()
        await user.click(screen.getByRole('button', { name: 'Continuer ici' }))
        expect(screen.queryByRole('dialog')).toBeNull()
    })

    it('partage l’adresse du site', async () => {
        const share = vi.fn().mockResolvedValue(undefined)
        permettreLePartage(share)
        const user = await ouvrir()
        await user.click(screen.getByRole('button', { name: 'M’envoyer le lien' }))
        expect(share).toHaveBeenCalledExactlyOnceWith({ title: 'War Seasons', url: window.location.origin })
        expect(screen.getByRole('status').textContent).toBe('')
    })

    it('ne signale rien quand le joueur referme le partage', async () => {
        permettreLePartage(vi.fn().mockRejectedValue(new DOMException('', 'AbortError')))
        const user = await ouvrir()
        await user.click(screen.getByRole('button', { name: 'M’envoyer le lien' }))
        expect(screen.getByRole('status').textContent).toBe('')
    })

    it('copie l’adresse quand le navigateur ne sait pas partager', async () => {
        const user = await ouvrir()
        await user.click(screen.getByRole('button', { name: 'M’envoyer le lien' }))
        expect(await navigator.clipboard.readText()).toBe(window.location.origin)
        expect(screen.getByRole('status').textContent).toContain('Lien copié')
    })

    it('donne l’adresse à recopier quand la copie est refusée', async () => {
        const user = await ouvrir()
        vi.spyOn(navigator.clipboard, 'writeText').mockRejectedValue(new Error('refusé'))
        await user.click(screen.getByRole('button', { name: 'M’envoyer le lien' }))
        expect(screen.getByRole('status').textContent).toContain(window.location.host)
    })
})
