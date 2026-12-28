'use client'

import { useEffect, useState } from 'react'
import { useCatalog, type TowerType } from '@/store/catalogStore'
import { MAP_THEMES } from './seasons'
import TowerPortrait from './TowerPortrait'
import { TowerIcon } from './UnitIcon'
import { towerLabel, towerNames, TOWER_ROLE } from './towerNames'

const fmt = new Intl.NumberFormat('fr-FR', { maximumFractionDigits: 2 })

/** Livre de consultation. Aucune action de construction ni d'achat ici. */
export default function Arsenal() {
    const { towers, maps, status, load } = useCatalog()
    const [type, selectType] = useState<TowerType>('ARCHER')
    const [season, selectSeason] = useState('spring')
    useEffect(() => { void load() }, [load])
    const spec = towers.find(t => t.type === type) ?? towers[0]
    const terrain = maps.find(m => m.id === season) ?? maps[0]
    if (status === 'error') return <button className="kcd-btn" onClick={() => void load()}>Recharger l’arsenal</button>
    if (!spec || !terrain) return <p>Ouverture de l’arsenal…</p>
    const wall = spec.type === 'WALL'
    // Le catalogue calcule aussi les paliers théoriques du mur. Dans le
    // client web, seules les tours offensives peuvent être améliorées.
    const levels = wall ? spec.levels.slice(0, 1) : spec.levels
    return (
        <div className="arsenal" data-season={terrain.biome}>
            <div role="group" aria-label="Défenses">
                {towers.map(t => <button key={t.type} aria-pressed={spec.type === t.type} onClick={() => selectType(t.type)}>
                    <TowerIcon type={t.type} size={48} biome={terrain.biome} />
                    {towerLabel(t.type)}
                </button>)}
            </div>
            <p>{TOWER_ROLE[spec.type]} {spec.unlockWave > 0 && <strong>Déblocage à la vague {spec.unlockWave}.</strong>}</p>
            <div className="arsenal-ranks">
                {levels.map((l, i) => (
                    <article key={l.level}>
                        <small>{wall ? spec.maxCount + ' murs maximum' : 'Niveau ' + l.level}</small>
                        <div className="arsenal-stage">
                            {wall ? <TowerIcon type="WALL" size={80} /> :
                                <TowerPortrait type={spec.type} level={l.level} biome={terrain.biome} size={192} active />}
                        </div>
                        <h3>{towerNames[spec.type]?.[i] ?? towerLabel(spec.type)}</h3>
                        <b>{i === 0 ? spec.cost : spec.levels[i-1].upgradeCost} or</b>
                        <dl>
                            {!wall && <>
                                <dt>Dégâts</dt><dd>{fmt.format(l.damage)}</dd>
                                <dt>Portée</dt><dd>{fmt.format(l.range)}</dd>
                            </>}
                            <dt>PV</dt><dd>{fmt.format(l.maxHp)}</dd>
                        </dl>
                    </article>
                ))}
            </div>
            {!wall && <div role="group" aria-label="Saison">
                {maps.map(m => <button key={m.id} aria-pressed={terrain.id === m.id} onClick={() => selectSeason(m.id)}>
                    {MAP_THEMES[m.id]?.season ?? m.name}
                </button>)}
            </div>}
        </div>
    )
}
