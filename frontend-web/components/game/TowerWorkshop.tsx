'use client'

import { useState } from 'react'
import { ArrowUp, Castle, Crosshair, Heart, Shield, Swords, X } from 'lucide-react'
import type { TowerData } from './GameScene'
import type { TowerSpec } from '@/store/catalogStore'
import { towerLabel, towerNames } from './towerNames'
import TowerPortrait from './TowerPortrait'

const targets = [
    { mode: 'CLOSEST', icon: Crosshair, title: 'Proche', hint: 'Vise l’ennemi le plus proche de la tour.' },
    { mode: 'FIRST', icon: Castle, title: 'Avancé', hint: 'Intercepte l’ennemi le plus près du château.' },
    { mode: 'STRONGEST', icon: Heart, title: 'Solide', hint: 'Vise la cible qui a le plus de points de vie.' },
] as const
const fmt = new Intl.NumberFormat('fr-FR', { maximumFractionDigits: 2 })
type Props = {
    tower: TowerData; spec: TowerSpec; gold: number; biome: string
    combat: boolean; pending: boolean; penalty: number
    onClose: () => void; onUpgrade: () => void; onTarget: (mode: NonNullable<TowerData['targetingMode']>) => void
}

export default function TowerWorkshop({ tower, spec, gold, biome, combat, pending, penalty, onClose, onUpgrade, onTarget }: Props) {
    const [look, setLook] = useState<number>()
    const { type, level = 1 } = tower
    const current = spec.levels[level - 1]
    if (!current) return null
    const next = spec.levels[level]
    const preview = look ?? level
    const target = targets.find(t => t.mode === tower.targetingMode) ?? targets[0]
    const cost = current.upgradeCost
    const stats = [
        { icon: Swords, label: 'Dégâts', value: current.damage, after: next?.damage },
        { icon: Crosshair, label: 'Portée', value: current.range - penalty, after: next && next.range - penalty },
        { icon: Shield, label: 'Solidité', value: current.maxHp, after: next?.maxHp },
    ]
    return (
        <section className="kcd-panel-titled workshop" aria-label="Tour sélectionnée">
            <button type="button" className="royal-close" aria-label="Fermer" onClick={onClose}><X size={17} /></button>
            <header>
                <div className="workshop-art"><TowerPortrait type={type} level={preview} size={128} biome={biome} active /></div>
                <div>
                    <small>{preview === level ? towerLabel(type) : 'Aperçu'} · Niv. {preview}</small>
                    <h2>{towerNames[type]?.[preview-1] ?? type}</h2>
                    <div className="workshop-levels">
                        {spec.levels.map(l => (
                            <button key={l.level} aria-pressed={preview === l.level} aria-label={'Voir le niveau ' + l.level}
                                data-built={l.level <= level} onClick={() => setLook(l.level)}>
                                <TowerPortrait type={type} level={l.level} size={36} biome={biome} />
                                <b>{l.level}</b>
                            </button>
                        ))}
                    </div>
                </div>
            </header>
            <div className="workshop-stats">
                <small>Caractéristiques</small><small>Niv. {level}</small>{next ? <small>Niv. {level+1}</small> : <span />}
                {stats.map(({ icon: Icon, label, value, after }) => (
                    <div key={label}>
                        <span><Icon size={14} /> {label}</span>
                        <b>{fmt.format(value)}</b>
                        {after != null ? <strong>{fmt.format(after)}</strong> : <span />}
                    </div>
                ))}
            </div>
            <div className="workshop-hp">PV actuels <b>{tower.hp ?? current.maxHp} / {tower.maxHp ?? current.maxHp}</b></div>
            {penalty > 0 && <p>Brume comprise · −{fmt.format(penalty)} de portée</p>}
            {next && !combat && next.range > current.range && <p className="workshop-key">Portée après amélioration</p>}
            {next ? (
                <button className="kcd-btn kcd-btn--primary" disabled={pending || combat || gold < cost} onClick={onUpgrade}>
                    <ArrowUp size={18} /> {pending ? 'En cours…' : 'Améliorer'} · {cost} or
                </button>
            ) : <strong className="workshop-max">Niveau maximum</strong>}
            {combat ? <p>Réglages disponibles entre les vagues.</p> :
                next && gold < cost && <p className="workshop-missing">Manque {cost - gold} or</p>}
            <fieldset disabled={combat || pending}>
                <legend>Priorité de tir</legend>
                <div>
                    {targets.map(({ mode, icon: Icon, title, hint }) => (
                        <button key={mode} aria-pressed={mode === target.mode} onClick={() => onTarget(mode)} title={hint}>
                            <Icon size={18} />{title}
                        </button>
                    ))}
                </div>
                <p>{target.hint} {type === 'BALLISTA' && 'Les grosses cibles restent prioritaires.'}</p>
            </fieldset>
        </section>
    )
}
