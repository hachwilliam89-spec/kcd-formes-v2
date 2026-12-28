'use client'

import { useState } from 'react'
import { ENEMY_TUTORIAL } from './tutorial'
import { EnemyIcon } from './UnitIcon'

type Props = { enemies?: string[]; discoveries?: string[] }

export default function Bestiary({ enemies = Object.keys(ENEMY_TUTORIAL), discoveries = [] }: Props) {
    const [selection, select] = useState<string>()
    const known = enemies.filter(type => Object.hasOwn(ENEMY_TUTORIAL, type))
    const type = selection && known.includes(selection) ? selection : known.find(t => discoveries.includes(t)) ?? known[0]
    if (!type) return null
    const entry = ENEMY_TUTORIAL[type]
    return (
        <section className="royal-book" aria-label="Bestiaire">
            <div className="royal-portrait"><EnemyIcon type={type} size={122} /></div>
            <div aria-live="polite">
                {discoveries.includes(type) && <small>Nouvelle menace</small>}
                <h3>{entry.title}</h3>
                <p>{entry.body}</p>
            </div>
            <div className="royal-roster">
                {known.map(t => (
                    <button key={t} type="button" aria-label={ENEMY_TUTORIAL[t].title} title={ENEMY_TUTORIAL[t].title}
                        aria-pressed={type === t} onClick={() => select(t)}>
                        <EnemyIcon type={t} size={40} />
                    </button>
                ))}
            </div>
        </section>
    )
}
