'use client'

import { useState } from 'react'
import { ENEMY_TUTORIAL, enemyEntry } from './tutorial'
import { EnemyIcon } from './UnitIcon'

type Props = { mapId?: string; enemies?: string[]; discoveries?: string[] }

export default function Bestiary({ mapId, enemies = Object.keys(ENEMY_TUTORIAL), discoveries = [] }: Props) {
    const [selection, select] = useState<string>()
    const known = enemies.filter(type => Object.hasOwn(ENEMY_TUTORIAL, type))
    const type = selection && known.includes(selection) ? selection : known.find(t => discoveries.includes(t)) ?? known[0]
    if (!type) return null
    const entry = enemyEntry(type,mapId)
    return (
        <section className="royal-book" aria-label="Bestiaire">
            <div className="royal-portrait"><EnemyIcon mapId={mapId} type={type} size={122} /></div>
            <div aria-live="polite">
                {discoveries.includes(type) && <small>Nouvelle menace</small>}
                <h3>{entry.title}</h3>
                <p>{entry.body}</p>
            </div>
            <div className="royal-roster">
                {known.map(t => (
                    <button key={t} type="button" aria-label={enemyEntry(t,mapId).title} title={enemyEntry(t,mapId).title}
                        aria-pressed={type === t} onClick={() => select(t)}>
                        <EnemyIcon mapId={mapId} type={t} size={40} />
                    </button>
                ))}
            </div>
        </section>
    )
}
