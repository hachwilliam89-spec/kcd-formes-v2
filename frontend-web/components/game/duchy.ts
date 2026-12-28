export const DUCHY_FRAMES = 12

// Seuils purement visuels. Une réparation parcourt les mêmes paliers en sens inverse.
export function damageStage(hp: number, maximum: number): number {
    if (maximum <= 0 || hp >= maximum) return 0
    if (hp <= 0) return 4
    if (hp * 3 <= maximum) return 3
    if (hp * 3 <= maximum * 2) return 2
    return 1
}

export function duchyTexture(mapId: string) {
    return '/duchies/' + (['spring', 'autumn', 'fourche'].includes(mapId) ? mapId : 'desert') + '.png'
}
