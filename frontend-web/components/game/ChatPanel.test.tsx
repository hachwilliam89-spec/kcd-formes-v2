import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { ChatPanel } from './ChatPanel'

describe('ChatPanel', () => {
    beforeEach(() => {
        // Absent de jsdom, qui ne calcule pas de mise en page.
        Element.prototype.scrollTo = vi.fn() as typeof Element.prototype.scrollTo
    })

    it('conserve le brouillon pendant une déconnexion', async () => {
        const user = userEvent.setup()
        const onSend = vi.fn()
        const { rerender } = render(<ChatPanel messages={[]} onSend={onSend} connected={false} />)
        const input = screen.getByRole<HTMLInputElement>('textbox')
        await user.type(input, 'Au pont !{Enter}')
        expect(onSend).not.toHaveBeenCalled()
        expect(input.value).toBe('Au pont !')
        rerender(<ChatPanel messages={[]} onSend={onSend} connected />)
        await user.click(screen.getByRole('button', { name: 'Envoyer' }))
        expect(onSend).toHaveBeenCalledExactlyOnceWith('Au pont !')
    })

    it('envoie le message sans espaces autour avec Entrée, puis vide la saisie', async () => {
        const user = userEvent.setup()
        const onSend = vi.fn()
        render(<ChatPanel messages={[]} onSend={onSend} />)
        const input = screen.getByPlaceholderText<HTMLInputElement>('Message…')
        await user.type(input, '  à l’attaque  {Enter}')
        expect(onSend).toHaveBeenCalledExactlyOnceWith('à l’attaque')
        expect(input.value).toBe('')
    })

    it('n’envoie pas de message vide', async () => {
        const user = userEvent.setup()
        const onSend = vi.fn()
        render(<ChatPanel messages={[]} onSend={onSend} />)
        await user.type(screen.getByPlaceholderText('Message…'), '   ')
        await user.click(screen.getByRole('button', { name: 'Envoyer' }))
        expect(onSend).not.toHaveBeenCalled()
    })

    it('distingue mes messages de ceux des autres', () => {
        render(
            <ChatPanel
                myId="p1"
                onSend={vi.fn()}
                messages={[
                    { senderId: 'p1', username: 'kim', text: 'salut', ts: 1 },
                    { senderId: 'p2', username: 'alex', text: 'prêt', ts: 2 },
                ]}
            />,
        )
        expect(screen.getByText('Toi')).toBeTruthy()
        expect(screen.getByText('alex')).toBeTruthy()
        expect(screen.queryByText('kim')).toBeNull()
    })
})
