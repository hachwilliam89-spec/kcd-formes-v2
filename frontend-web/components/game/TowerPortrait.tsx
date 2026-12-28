import { type CSSProperties } from 'react'
import { height, width, towerPose, towerTexture, weaponOffset, frames } from './towerArt'

export default function TowerPortrait({ type, level = 1, biome = 'desert', size = 64, active = false }: {
    type: string; level?: number; biome?: string; size?: number; active?: boolean
}) {
    const pose = towerPose(type, level)
    if (!pose) return null
    const line = (row: number) => row * 100 / (weaponOffset * 2 - 1) + '%'
    return (
        <span aria-hidden className="fort-sprite" style={{
            height: size, width: size * width / height,
            '--atlas': 'url(' + towerTexture(biome) + ')',
            '--sheet-size': frames * 100 + '% ' + weaponOffset * 200 + '%',
            '--base': line(pose.row + (active && !pose.rotates ? weaponOffset : 0)),
            '--weapon': line(pose.row + weaponOffset),
            '--mount': (pose.pivot / height - .5) * 100 + '%',
        } as CSSProperties}>
            {pose.rotates && <span className={active ? 'fort-fire' : ''} />}
        </span>
    )
}
