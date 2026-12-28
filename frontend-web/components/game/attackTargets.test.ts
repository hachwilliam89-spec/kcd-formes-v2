import { expect, it } from 'vitest'
import { attackTargets } from './attackTargets'

it('conserve la position du coup fatal sans réintroduire les fuyards ou écraser une position à jour', () => {
    const dead = { id: 'mort', x: 5, y: 1 }
    const moved = { id: 'en-vie', x: 8, y: 3 }
    const previous = [dead, { ...moved, x: 7 }, { id: 'sorti', x: 19, y: 13 }]
    const current = [moved]
    const positions = attackTargets(current, previous, ['mort', 'inconnu'])
    expect(positions.get('mort')).toEqual(dead)
    expect(positions.get('en-vie')).toEqual(moved)
    expect(positions.size).toBe(2)
    expect(current).toEqual([moved])
})
