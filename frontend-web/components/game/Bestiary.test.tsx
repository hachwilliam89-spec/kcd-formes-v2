import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { expect, it } from 'vitest'
import Bestiary from './Bestiary'
import { ENEMY_TUTORIAL } from './tutorial'

it('présente en priorité la nouvelle menace de la vague et permet de consulter les autres', async () => {
    const user = userEvent.setup()
    render(<Bestiary enemies={['GOBLIN', 'SAPEUR']} discoveries={['SAPEUR']} />)
    expect(screen.getByText(ENEMY_TUTORIAL.SAPEUR.body)).toBeTruthy()
    await user.click(screen.getByRole('button', { name: ENEMY_TUTORIAL.GOBLIN.title }))
    expect(screen.getByText(ENEMY_TUTORIAL.GOBLIN.body)).toBeTruthy()
    expect(screen.queryByRole('button', { name: ENEMY_TUTORIAL.TROLL.title })).toBeNull()
})
