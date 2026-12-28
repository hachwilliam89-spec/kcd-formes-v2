import { expect, it } from 'vitest'
import { damageStage } from './duchy'

it('montre le premier coup puis les brèches, les incendies et la ruine', () => {
    expect([150,149,101,100,51,50,1,0].map(hp => damageStage(hp,150))).toEqual([0,1,1,2,2,3,3,4])
})
it('restaure les fortifications après réparation et tient compte des PV maximum', () => {
    expect([20,60,90,120].map(hp => damageStage(hp,120))).toEqual([3,2,1,0])
    expect(damageStage(0,0)).toBe(0)
    expect(damageStage(-1,80)).toBe(4)
    expect(damageStage(100,80)).toBe(0)
})
