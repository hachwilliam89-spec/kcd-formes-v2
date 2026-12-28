import type { MapLayout } from '@/store/catalogStore'

/**
 * Petite carte 5×3 telle que la renvoie GET /api/v1/maps/{id} : une route droite
 * sur la rangée du milieu, constructible de part et d'autre.
 */
export function mapLayout(overrides: Partial<MapLayout> = {}): MapLayout {
    const row = (y: number) => [0, 1, 2, 3, 4].map((x) => ({ x, y }))
    return {
        id: 'desert',
        width: 5,
        height: 3,
        terrain: 'DESERT',
        castle: { x: 4, y: 1 },
        spawns: [{ x: 0, y: 1 }],
        lanes: [[{ x: 0, y: 1 }, { x: 4, y: 1 }]],
        lanePaths: [row(1)],
        corridorHalfWidth: 0,
        wideSpots: [],
        corridorCells: row(1),
        buildableCells: [...row(0), ...row(2)],
        waterCells: [],
        bankCells: [],
        seasonalRules: {
            floodInterval: 3,
            mudSpeedFactor: 0.6,
            fogRangePenalty: 1,
            hailDamageFactor: 1.25,
            fertileGoldFactor: 1.2,
            fogDamageTakenFactor: 0.45,
        },
        ...overrides,
    }
}
