import { bossVariant } from './boss'
import TowerPortrait from './TowerPortrait'

import { actors, enemyTexture, enemyFrames } from './siege'

export function TowerIcon({ type, size = 24, biome }: { type: string; size?: number; biome?: string }) {
    if (type !== 'WALL') return <TowerPortrait type={type} size={size} biome={biome} />
    return (
        <img
            src="/fortifications/wall.png"
            alt=""
            aria-hidden
            style={{ width: size, height: size, objectFit: 'contain', imageRendering: 'pixelated', flex: 'none' }}
        />
    )
}

export function EnemyIcon({ type, size = 24, mapId }: { type: string; size?: number; mapId?: string }) {
    const actor = actors[type]
    if (!actor) return null
    return (
        <span
            data-double-row={actor.walk > actor.columns || undefined}
            aria-hidden
            style={{
                width: size,
                height: size,
                display: 'inline-block',
                flex: 'none',
                backgroundImage: `url(${enemyTexture(type, type === 'BOSS_WARLORD' ? bossVariant(mapId) : 0)})`,
                backgroundSize: `${actor.columns * size}px ${Math.ceil(enemyFrames(type) / actor.columns) * size}px`, // toute la planche mise à l'échelle → 1 frame = size
                backgroundPosition: '0 0',                              // frame 0 (pose de marche)
                backgroundRepeat: 'no-repeat',
                imageRendering: 'pixelated',
            }}
        />
    )
}
