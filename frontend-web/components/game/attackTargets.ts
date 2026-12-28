/** Les morts ne figurent plus dans le tick qui annonce le coup fatal.
 * Récupérer leur position pour les effets seuls, sans les remettre en jeu. */
export function attackTargets<T extends { id: string }>(current: T[], previous: T[], deaths: string[]) {
    const targets = new Map(current.map(enemy => [enemy.id, enemy]))
    if (!deaths.length) return targets
    const dying = new Set(deaths)
    for (const enemy of previous) {
        if (dying.has(enemy.id) && !targets.has(enemy.id)) targets.set(enemy.id, enemy)
    }
    return targets
}
