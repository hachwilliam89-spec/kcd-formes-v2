import { afterEach, expect, it, vi } from 'vitest'

afterEach(() => {
    vi.useRealTimers()
    vi.unstubAllGlobals()
})

it('alterne les thèmes et laisse respirer le siège sans relancer la piste à chaque vague', async () => {
    vi.useFakeTimers()
    const node = { connect: vi.fn(), gain: { cancelScheduledValues: vi.fn(), setValueAtTime: vi.fn(), setTargetAtTime: vi.fn() } }
    vi.stubGlobal('AudioContext', class {
        state = 'running'
        createGain() { return node }
        createMediaElementSource() { return node }
    })
    vi.stubGlobal('fetch', async () => ({ ok: false }))
    const player = {
        paused: true, ended: false, src: '', onended: () => {},
        async play() { this.paused = false; this.ended = false },
        pause() { this.paused = true },
    }
    vi.stubGlobal('Audio', class { constructor() { return player } })
    const { audio } = await import('./audio')
    const finish = () => { player.ended = player.paused = true; player.onended() }
    audio.music('menu')
    expect(player.src).toContain('duchies')
    finish()
    vi.advanceTimersByTime(1500)
    expect(player.src).toContain('seasons')
    audio.music('game')
    vi.advanceTimersByTime(650)
    expect(player.src).toContain('siege')
    finish()
    audio.music('game')
    vi.advanceTimersByTime(7900)
    expect(player.paused).toBe(true)
    vi.advanceTimersByTime(100)
    expect(player.paused).toBe(false)
    finish()
    audio.music(null)
    vi.advanceTimersByTime(9000)
    expect(player.paused).toBe(true)
})
