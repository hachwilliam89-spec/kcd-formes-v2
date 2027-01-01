import { render, screen, within } from '@testing-library/react'
import { describe, expect, it } from 'vitest'
import Ranking from './Ranking'

const top = Array.from({ length: 20 }, (_, i) => ({ rank: i + 1, username: `Joueur ${i + 1}`, bestWave: 50 - i }))

describe('Ranking', () => {
    it('annonce la place du joueur hors de la liste qui défile', () => {
        render(<Ranking top={top} me={{ rank: 34, username: 'Kim', bestWave: 3 }} total={120} username="Kim" />)
        const list = screen.getByRole('list')
        expect(within(list).getAllByRole('listitem')).toHaveLength(20)
        expect(list.contains(screen.getByText('Toi : 34e sur 120'))).toBe(false)
        // La liste défile aussi au clavier.
        expect(list.tabIndex).toBe(0)
    })

    it('écrit « 1er » et distingue la ligne du joueur', () => {
        render(<Ranking top={top} me={{ rank: 1, username: 'Joueur 1', bestWave: 50 }} total={20} username="Joueur 1" />)
        expect(screen.getByText('Toi : 1er sur 20')).toBeTruthy()
        expect(screen.getAllByRole('listitem').filter((line) => line.getAttribute('aria-current'))).toHaveLength(1)
    })

    it('explique comment entrer au classement quand le joueur n’y est pas', () => {
        render(<Ranking top={top} me={null} total={20} username="Kim" />)
        expect(screen.getByText('Repousse une vague pour entrer au classement.')).toBeTruthy()
    })

    it('dit à un invité qu’il faut un compte', () => {
        render(<Ranking top={top} me={null} total={20} username="Invité-1" guest />)
        expect(screen.getByText('Crée un compte pour entrer au classement.')).toBeTruthy()
    })

    it('annonce une carte sans score', () => {
        render(<Ranking top={[]} me={null} total={0} username="Kim" />)
        expect(screen.getByText('Aucun score sur cette carte pour l’instant.')).toBeTruthy()
        expect(screen.queryByRole('list')).toBeNull()
    })
})
