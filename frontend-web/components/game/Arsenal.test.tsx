import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { expect, it, vi } from 'vitest'
import Arsenal from './Arsenal'

vi.mock('@/store/catalogStore', () => ({
    useCatalog: () => {
        const levels = [
            { level: 1, damage: 8, range: 3, maxHp: 120, upgradeCost: 87 },
            { level: 2, damage: 11, range: 3.6, maxHp: 150, upgradeCost: 0 },
        ]
        return {
            maps: [{ id: 'spring', name: 'Valfleur', biome: 'spring' }, { id: 'fourche', name: 'Nordheim', biome: 'snow' }],
            towers: [{ type: 'ARCHER', cost: 46, levels }, { type: 'WALL', cost: 29, levels, maxCount: 7 }],
            status: 'ready', load: vi.fn(),
        }
    },
}))

it('compare les coûts du catalogue et limite la palissade aux options du jeu', async () => {
    const user = userEvent.setup()
    render(<Arsenal />)
    expect(screen.getByText('46 or')).toBeTruthy()
    expect(screen.getByText('87 or')).toBeTruthy()
    await user.click(screen.getByRole('button', { name: 'Nordheim · Hiver' }))
    expect(screen.getByRole('button', { name: 'Nordheim · Hiver', pressed: true })).toBeTruthy()
    await user.click(screen.getByRole('button', { name: 'Mur' }))
    expect(screen.getAllByRole('article')).toHaveLength(1)
    expect(screen.getByText('29 or')).toBeTruthy()
    expect(screen.getByText('7 murs maximum')).toBeTruthy()
})
