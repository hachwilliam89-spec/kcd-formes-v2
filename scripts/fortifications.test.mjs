import { test } from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'

test('Les trois guérites dominent les affûts de siège et chaque étage gagné se voit', () => {
    const { mounts } = JSON.parse(readFileSync(new URL('../frontend-web/components/game/fortifications.json', import.meta.url)))
    for (let niveau = 0; niveau < 3; niveau++) {
        assert.ok(mounts.BALLISTA[niveau] - mounts.ARCHER[niveau] >= 10, 'Au moins un quart de case entre les pivots')
        if (niveau === 0) continue
        for (const pivots of [mounts.ARCHER, mounts.BALLISTA]) {
            assert.ok(pivots[niveau - 1] - pivots[niveau] >= 4, 'Chaque promotion gagne au moins quatre pixels')
        }
    }
})
