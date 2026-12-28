import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { expect, it, vi } from 'vitest'
import type { TowerSpec } from '@/store/catalogStore'
import TowerWorkshop from './TowerWorkshop'

const spec: TowerSpec = {
    type: 'ARCHER', placement: 'OFF_CORRIDOR', cost: 50, attackSpeed: 0.6,
    damageType: 'SINGLE_TARGET', splashRadius: 0, heavyTargetMultiplier: 1, unlockWave: 0, maxCount: 0,
    levels: [
        { level: 1, damage: 13, range: 3, maxHp: 120, upgradeCost: 87 },
        { level: 2, damage: 19, range: 3.6, maxHp: 150, upgradeCost: 0 },
    ],
}
const props = {
    tower: { id: 'a', type: 'ARCHER' as const, x: 2, y: 1, level: 1 }, spec, gold: 90, biome: 'spring',
    combat: false, pending: false, penalty: 0, onClose: vi.fn(), onUpgrade: vi.fn(), onTarget: vi.fn(),
}
it('permet d’examiner le palier suivant sans acheter et déduit la brume des deux portées', async () => {
    const user = userEvent.setup()
    render(<TowerWorkshop {...props} penalty={1} />)
    await user.click(screen.getByRole('button', { name: 'Voir le niveau 2' }))
    expect(props.onUpgrade).not.toHaveBeenCalled()
    expect(screen.getByText('2,6')).toBeTruthy()
    await user.click(screen.getByRole('button', { name: /Améliorer.*87/ }))
    expect(props.onUpgrade).toHaveBeenCalledTimes(1)
})
it('respecte le prix, le verrouillage en combat et le dernier palier du catalogue', () => {
    const { rerender } = render(<TowerWorkshop {...props} gold={75} />)
    const upgrade = () => screen.getByRole<HTMLButtonElement>('button', { name: /Améliorer/ })
    expect(upgrade().disabled).toBe(true)
    expect(screen.getByText(/Manque 12 or/)).toBeTruthy()
    rerender(<TowerWorkshop {...props} combat />)
    expect(upgrade().disabled).toBe(true)
    rerender(<TowerWorkshop {...props} tower={{...props.tower, level: 2}} />)
    expect(screen.queryByRole('button', { name: /Améliorer/ })).toBeNull()
    expect(screen.getByText('Niveau maximum')).toBeTruthy()
})
