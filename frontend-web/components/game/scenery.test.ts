import { expect, it } from 'vitest'
import { mapLayout } from '@/testing/mapLayout'
import { buildMapDef } from './maps'
import { sceneryFor } from './scenery'

const land = { width: 20, height: 16, corridorCells: [], buildableCells: [] }

it('retire toute la ruine si une de ses cases change de rôle dans le catalogue', () => {
    const open = buildMapDef(mapLayout(land))
    const arch = sceneryFor(open).find(s => s.kind === 'arch')!
    expect(arch).toBeDefined()
    const cell = { x: Math.floor((arch.x+arch.w-1)/20), y: Math.floor((arch.y+arch.h-1)/20) }
    for (const cells of ['buildableCells', 'corridorCells', 'waterCells', 'bankCells']) {
        const updated = buildMapDef(mapLayout({ ...land, [cells]: [cell] }))
        expect(sceneryFor(updated).some(s => s.kind === 'arch')).toBe(false)
    }
})

it('ne place les barques que sur de l’eau et respecte les limites du terrain', () => {
    const spring = { ...land, id: 'spring' }
    expect(sceneryFor(buildMapDef(mapLayout(spring))).some(s => s.kind === 'boat')).toBe(false)
    const waterCells = Array.from({ length: 320 }, (_, i) => ({ x: i%20, y: Math.floor(i/20) }))
    const lake = sceneryFor(buildMapDef(mapLayout({ ...spring, waterCells })))
    expect(lake.filter(s => s.kind === 'boat').map(s => s.flip)).toEqual([false,true])
    expect(lake.every(s => s.water)).toBe(true)
    expect(sceneryFor(buildMapDef(mapLayout({ width: 1, height: 1 })))).toEqual([])
    expect(sceneryFor(buildMapDef(mapLayout({ ...land, id: 'inconnue' })))).toEqual([])
})

it('garde les habitations plus basses que les tours et anime la basse-cour', () => {
    const props = ['spring','fourche','autumn'].flatMap(id => sceneryFor(buildMapDef(mapLayout({...land,id}))))
    const homes = props.filter(s => s.kind === 'chalet' || s.kind === 'lodge')
    expect(homes.length).toBeGreaterThan(3)
    expect(homes.every(s => s.h <= 20 && s.w <= 26)).toBe(true)
    expect(props.some(s => s.kind === 'sheep' && s.animated)).toBe(true)
})
