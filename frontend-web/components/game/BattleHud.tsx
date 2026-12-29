'use client'

import { useState, useRef, useEffect, type ReactNode } from 'react'
import { towerLevel, towerRangeAt, type TowerSpec, type TowerType } from '@/store/catalogStore'
import { towerLabel, TOWER_ROLE } from './towerNames'
import { EnemyIcon, TowerIcon } from './UnitIcon'
import Overlay from './Overlay'
import AudioControls from './AudioControls'
import { enemyEntry } from './tutorial'
import { MAP_THEMES } from './seasons'
import { bossVariant } from './boss'

export type BossHealth = { hp:number; maxHp:number }

export function Gauge({hp,maxHp,boss=false}:BossHealth & {boss?:boolean}) {
    const pct = Math.min(100,Math.max(0,100*hp/Math.max(1,maxHp)))
    return <span className="hud-gauge" data-critical={boss || pct<=30} aria-hidden>
        <span style={{width:pct+'%'}} />
    </span>
}

type HeaderProps = BossHealth & {
    mapId:string; mode:string; wave:number; phase:string; gold:number
    player?:string; income?:number; children:ReactNode; paused?:boolean; onPause?:()=>void
}

export function BattleHeader({mapId,mode,wave,phase,hp,maxHp,gold,player,income,paused,onPause,children}:HeaderProps) {
    const [help,setHelp]=useState(false)
    const menu=useRef<HTMLDetailsElement>(null)
    useEffect(()=>{
        const outside=(e:PointerEvent)=>{
            if(menu.current?.open && !menu.current.contains(e.target as Node)) menu.current.open=false
        }
        document.addEventListener('pointerdown',outside)
        return ()=>document.removeEventListener('pointerdown',outside)
    },[])
    return <header className="hud-head hud-panel">
        <div className="hud-home">
            <span className="hud-crest" style={{backgroundPosition:bossVariant(mapId)*100/3+'% 50%'}} />
            <div className="hud-life">
                <div><strong>Château</strong><b>{hp} / {maxHp}</b></div>
                <Gauge hp={hp} maxHp={maxHp}/>
            </div>
            <span className="hud-mode">{mode}</span>
        </div>
        <div className="hud-banner"><strong>Vague {wave}</strong><span>{paused?'Pause':phase}</span></div>
        <div className="hud-controls">
            <span className="hud-player">{player}</span>
            <div className="hud-gold"><span>{gold}<span className="sr-only"> or</span></span>
                {income!==undefined && <small>+{income}/vague</small>}
            </div>
            <AudioControls direct/>
            {onPause && <button className="hud-key hud-pause" onClick={onPause} aria-label={paused?'Reprendre':'Pause'}>{paused?'▶':'Ⅱ'}</button>}
            <details ref={menu} className="hud-menu" onKeyDown={e=>{
                if(e.key==='Escape'){e.currentTarget.open=false;e.stopPropagation()}
            }} onBlur={e=>{if(e.relatedTarget && !e.currentTarget.contains(e.relatedTarget))e.currentTarget.open=false}}>
                <summary className="hud-key" aria-label="Menu de partie">☰</summary>
                <div className="hud-panel" onClick={e=>{
                    const button = (e.target as HTMLElement).closest('button')
                    if(button?.parentElement===e.currentTarget)e.currentTarget.closest('details')?.removeAttribute('open')
                }}>
                    <div className="flex items-center justify-between gap-2"><strong>{mode}</strong><AudioControls/></div>
                    <button className="hud-help-button" onClick={()=>setHelp(true)}>Commandes</button>
                    {children}
                </div>
            </details>
        </div>
        {help && <Overlay label="Commandes" onDismiss={()=>setHelp(false)}>
            <section className="hud-help hud-panel">
                <h2>Commandes</h2>
                <table>
                    <thead><tr><th>Action</th><th>Clavier</th><th>Manette</th></tr></thead>
                    <tbody>
                        <tr><td>Viser</td><td>Flèches · ZQSD / WASD</td><td>Stick gauche ou croix</td></tr>
                        <tr><td>Choisir une tour</td><td>1 à 5</td><td>LB / RB</td></tr>
                        <tr><td>Valider</td><td>Entrée</td><td>A</td></tr>
                        <tr><td>Retour</td><td>Échap</td><td>B</td></tr>
                        <tr><td>Parcourir les commandes</td><td>Tab / Maj + Tab</td><td>Y puis croix</td></tr>
                        <tr><td>Couper le son</td><td>M</td><td>LT</td></tr>
                        {mode==='Versus' && <tr><td>Envois</td><td>Tab</td><td>X</td></tr>}
                        {mode==='Survie solo' && <>
                            <tr><td>Lancer la vague</td><td>Espace</td><td>X</td></tr>
                            <tr><td>Pause</td><td>P</td><td>Start</td></tr>
                        </>}
                        <tr><td>Aide</td><td>?</td><td>Select</td></tr>
                    </tbody>
                </table>
                <p>Sans curseur, la première validation affiche la case visée.</p>
                <button className="hud-key" onClick={()=>setHelp(false)}>Fermer</button>
            </section>
        </Overlay>}
    </header>
}

// En duel, plusieurs boss peuvent être envoyés sur la même voie.
export function BossBar({mapId,bosses}:{mapId:string;bosses:BossHealth[]}) {
    const boss = bosses.reduce((total,enemy) => ({
        hp: total.hp + Math.max(0,enemy.hp), maxHp: total.maxHp + enemy.maxHp
    }), {hp:0,maxHp:0})
    return <div className="hud-boss">
        <span className="hud-portrait hud-panel"><EnemyIcon type="BOSS_WARLORD" size={76} mapId={mapId}/></span>
        <div className="hud-life">
            <div><strong>{enemyEntry('BOSS_WARLORD',mapId).title}{bosses.length>1 && ' ×'+bosses.length}</strong><small>Boss</small><b>{boss.hp} / {boss.maxHp}</b></div>
            <Gauge {...boss} boss/>
        </div>
    </div>
}

export function LandPanel({mapId,name,children}:{mapId:string;name:string;children?:ReactNode}) {
    return <section className="hud-land hud-panel" data-map={mapId}>
        <div className="hud-panorama"/>
        <h3>Duché {['du Printemps','de l’Été','de l’Automne','de l’Hiver'][bossVariant(mapId)]}</h3>
        <strong>{name}</strong>
        {children ?? <small>{MAP_THEMES[mapId]?.challenge}</small>}
    </section>
}

export function WaveBook({mapId,enemies,discoveries=[]}:{mapId:string;enemies:string[];discoveries?:string[]}) {
    const [selection,select] = useState('')
    const type = enemies.includes(selection) ? selection : enemies.includes('BOSS_WARLORD') ? 'BOSS_WARLORD' : enemies[0]
    const entry = type && enemyEntry(type,mapId)
    if(!entry)return null
    return <section className="hud-book hud-panel">
        <h3>Bestiaire</h3>
        <div className="hud-roster">{enemies.map(t=>
            <button key={t} className="hud-slot" aria-pressed={t===type} onClick={()=>select(t)}>
                <EnemyIcon type={t} size={48} mapId={mapId}/>
                <span>{enemyEntry(t,mapId)?.title ?? t}{discoveries.includes(t) && <small>Nouveau</small>}</span>
            </button>)}</div>
        <div className="hud-divider"/>
        <div className="hud-dais"><EnemyIcon type={type} size={106} mapId={mapId}/></div>
        <strong>{type==='BOSS_WARLORD'?['Étreinte des racines','Souffle solaire','Lame écarlate','Lance de glace'][bossVariant(mapId)]:entry.title}</strong>
        <p>{entry.body}</p>
    </section>
}

const fire:Record<TowerType,[string,string]> = {
    ARCHER:['Tir rapide','Rapide'],MAGE:['Rayon continu','Continue'],CATAPULT:['Dégâts de zone','Lente'],
    BALLISTA:['Longue portée','Lente'],WALL:['Barrage','—']
}

type DefensesProps = {
    towers:TowerSpec[]; biome?:string; gold:number; selected:TowerType|null
    onSelect:(type:TowerType)=>void; bestWave?:number; disabled?:boolean; highlight?:boolean
}

export function Defenses({towers,biome,gold,selected,onSelect,bestWave,disabled,highlight}:DefensesProps) {
    const current=towers.find(t=>t.type===selected)
    const stats=current && towerLevel(current)
    return <aside className="hud-defenses hud-panel" data-highlight={highlight}>
        <h3>Défenses</h3>
        <div className="hud-list">
            {towers.map(({type,cost,unlockWave},i)=>{
                const locked=bestWave!==undefined && bestWave<unlockWave
                const label=towerLabel(type)
                return <button key={type} className="hud-slot" onClick={()=>onSelect(type)}
                    title={locked?label+' · débloqué à la vague '+unlockWave:TOWER_ROLE[type]}
                    disabled={disabled || locked} aria-pressed={type===selected} data-locked={locked}>
                    <TowerIcon type={type} biome={biome} size={72}/>
                    <span>{label}
                        {locked?<small>Vague {unlockWave}</small>:<b data-poor={gold<cost}>{cost}<span className="sr-only"> or</span></b>}
                    </span>
                    {bestWave!==undefined && <kbd>{i+1}</kbd>}
                </button>
            })}
        </div>
        <div className="hud-divider"/>
        {selected && stats ? <div className="hud-spec">
            <strong>{fire[selected][0]}</strong><p>{TOWER_ROLE[selected]}</p>
            <dl>
                <dt>Solidité</dt><dd>{stats.maxHp} PV</dd>
                {selected!=='WALL' && <>
                    <dt>Dégâts</dt><dd>{stats.damage}</dd>
                    <dt>Portée</dt><dd>{towerRangeAt(selected).toLocaleString('fr-FR',{maximumFractionDigits:1})}</dd>
                    <dt>Cadence</dt><dd>{fire[selected][1]}</dd>
                </>}
            </dl>
        </div>:<p>Choisis une défense à poser ou une tour à inspecter.</p>}
    </aside>
}
