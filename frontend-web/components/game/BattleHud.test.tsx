import { render, screen } from '@testing-library/react'
import userEvent from '@testing-library/user-event'
import { expect, it, vi } from 'vitest'
import { BattleHeader, BossBar, WaveBook, Defenses } from './BattleHud'
import { enemyEntry } from './tutorial'
import type { TowerSpec } from '@/store/catalogStore'

it('affiche les PV des boss encore présents et le nom du gardien local', () => {
    const boss = { hp: 612, maxHp: 900 }
    const { rerender } = render(<BossBar mapId="desert" bosses={[boss]} />)
    expect(screen.getByText('Dragon solaire')).toBeTruthy()
    expect(screen.getByText('612 / 900')).toBeTruthy()
    rerender(<BossBar mapId="fourche" bosses={[boss, { hp: 200, maxHp: 400 }]} />)
    expect(screen.getByText('Veilleuse des glaces ×2')).toBeTruthy()
    expect(screen.getByText('812 / 1300')).toBeTruthy()
})

it('propose la pause seulement quand le mode sait suspendre sa vague', async () => {
    const user = userEvent.setup()
    const pause = vi.fn()
    const props = { mapId:'spring', wave:2, hp:50, maxHp:100, gold:60, phase:'En combat', children:null }
    const { rerender } = render(<BattleHeader {...props} mode="Coop" />)
    expect(screen.queryByLabelText('Pause')).toBeNull()
    rerender(<BattleHeader {...props} mode="Survie solo" onPause={pause} />)
    await user.click(screen.getByLabelText('Pause'))
    expect(pause).toHaveBeenCalledOnce()
})

it('privilégie le boss puis permet de consulter son escorte', async () => {
    const user = userEvent.setup()
    render(<WaveBook mapId="desert" enemies={['GOBLIN','BOSS_WARLORD']} />)
    expect(screen.getByText('Souffle solaire')).toBeTruthy()
    await user.click(screen.getByRole('button',{name:'Gobelin'}))
    expect(screen.getByText(enemyEntry('GOBLIN','desert').body)).toBeTruthy()
})

it('réserve le verrou de progression au solo et conserve le prix du catalogue', async () => {
    const user = userEvent.setup()
    const select = vi.fn()
    const towers:TowerSpec[] = [{ type:'BALLISTA', cost:190, unlockWave:10, placement:'OFF_CORRIDOR',
        damageType:'SINGLE_TARGET', attackSpeed:1, splashRadius:0, heavyTargetMultiplier:2,
        maxCount:0, levels:[] }]
    const props = { towers, selected:null, gold:100, onSelect:select }
    const { rerender } = render(<Defenses {...props} bestWave={3} />)
    await user.click(screen.getByRole('button',{name:/Baliste/}))
    expect(select).not.toHaveBeenCalled()
    rerender(<Defenses {...props} />)
    await user.click(screen.getByRole('button',{name:/Baliste.*190/}))
    expect(select).toHaveBeenCalledWith('BALLISTA')
})
