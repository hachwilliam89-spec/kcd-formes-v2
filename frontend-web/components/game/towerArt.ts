import sheet from './fortifications.json'

export const { width, height, frames } = sheet
export const weaponOffset = sheet.types.length * sheet.mounts.ARCHER.length
export const towerTexture = (biome: string) => '/fortifications/' + (sheet.seasons.includes(biome) ? biome : 'desert') + '.png'

export function towerPose(type: string, level = 1) {
    const index = sheet.types.indexOf(type)
    if (index < 0) return null
    const anchors = sheet.mounts[type as keyof typeof sheet.mounts]
    const tier = Math.max(0, Math.min(anchors.length - 1, level - 1))
    return { row: index * anchors.length + tier, pivot: anchors[tier], rotates: type !== 'MAGE' }
}
