'use client'

// Page multi VERSUS (rush) : lobby puis duel. Chacun défend SON château ; tu
// dépenses de l'or pour envoyer des ennemis chez l'adversaire (ce qui augmente
// ton revenu passif). Dernier château debout gagne. Voir docs/MULTIPLAYER.md.
//
// UX : plateau plein écran (flex-1) + barre d'action en bas (Tours + Envois en
// pastilles color-codées) → tout tient sans scroll, se réagence en fenêtre étroite.
import IconeCour from '@/components/game/IconeCour'
import AudioControls from '@/components/game/AudioControls'
import { BoardNotice } from '@/components/game/BoardNotice'
import { Crown } from 'lucide-react'
import RoomCode from '@/components/game/RoomCode'
import RewardIcon from '@/components/game/RewardIcon'
import { BattleHeader, Defenses, BossBar, Gauge } from '@/components/game/BattleHud'
import Brand from '@/components/brand/Brand'
import { useEffect, useMemo, useRef, useState } from 'react'
import dynamic from 'next/dynamic'
import { useRouter } from 'next/navigation'
import { useAuthStore } from '@/store/authStore'
import { useVersus } from '@/hooks/useVersus'
import type { CoopCanvasHandle } from '@/components/coop/CoopCanvas'
import { EnemyIcon } from '@/components/game/UnitIcon'
import { enemyEntry } from '@/components/game/tutorial'
import { ChatPanel, type ChatMessage } from '@/components/game/ChatPanel'
import { MiniBoard, TOWER_COLOR, TOWER_LABEL } from '@/components/game/MiniBoard'
import { TOP_RESERVED_ROWS } from '@/components/game/constants'
import { mapIsCorridor, mapIsBuildable } from '@/components/game/maps'
import { useCatalog, getMapDef, type TowerType } from '@/store/catalogStore'
import MapSelector from '@/components/game/MapSelector'
import { audio } from '@/lib/audio'
import type { PlacementVerdict } from '@/components/game/GameScene'

const CoopCanvas = dynamic(() => import('@/components/coop/CoopCanvas'), {
    ssr: false,
    loading: () => (
        <div className="w-full h-full bg-slate-900 flex items-center justify-center">
            <p className="text-slate-400">Chargement du plateau…</p>
        </div>
    ),
})

const BONUSES: { type: string; label: string }[] = [
    { type: 'GOLD_INJECTION', label: 'Or' },
    { type: 'CASTLE_REPAIR', label: 'Château' },
    { type: 'TOWER_REPAIR', label: 'Tours' },
]

// Tuto guidé : le Héraut parle dans le chat, et chaque phrase surligne la zone
// (target) qu'elle décrit — plateau, barre des tours, envois, panneau, adversaire.
const TUTO_STEPS: { target: string; text: string }[] = [
    { target: 'board', text: "Bienvenue, seigneur ! Voici ton champ de bataille — protège ton château." },
    { target: 'towers', text: "Pose tes tours depuis les défenses, sur les cases hors du chemin." },
    { target: 'sends', text: "Dépense ton or ici pour envoyer des créatures chez l'adversaire — ton revenu grimpe." },
    { target: 'bonus', text: "Tous les 50 ennemis tués, un bonus t'attend sur le plateau." },
    { target: 'opponent', text: "Garde un œil sur l'adversaire ici. Le dernier château debout l'emporte !" },
]

// Libellés des envois (présentation) ; liste, coûts et revenus : catalogue du
// serveur (GET /api/v1/versus/sends, miroir de SendCatalog).
const SEND_LABEL: Record<string, string> = {
    GOBLIN: 'Gobelin',
    ORC: 'Orc',
    TROLL: 'Troll de roche',
    SAPEUR: 'Sapeur',
    DARK_KNIGHT: 'Chevalier noir',
    CHARIOT: 'Troll des glaces',
    BOSS_WARLORD: 'Seigneur écarlate',
}

export default function VersusPage() {
    const router = useRouter()
    const { player, isAuthenticated, hasHydrated } = useAuthStore()
    const { connected, error, match, myHud, oppHud, winnerId, chat, actions } = useVersus(player?.playerId)

    const [code, setCode] = useState('')
    const [pendingMapId, setPendingMapId] = useState<string>('desert')
    const [selectedTower, setSelectedTower] = useState<TowerType>('ARCHER')
    // Catalogue du serveur (tours + cartes) : chargé une fois, le plateau attend `ready`.
    const { status: catalogStatus, towers: towerSpecs, sends, load: loadCatalog } = useCatalog()
    useEffect(() => { void loadCatalog() }, [loadCatalog])
    const costOf = (type: string) => towerSpecs.find((s) => s.type === type)?.cost ?? 0
    const onCorridorOf = (type: string) => towerSpecs.find((s) => s.type === type)?.placement === 'ON_CORRIDOR'
    const [notice, setNotice] = useState<string | null>(null)
    const canvasRef = useRef<CoopCanvasHandle>(null)
    const [sideOpen,setSideOpen] = useState(false)
    // Tuto guidé : au lancement, on dévoile une phrase du Héraut toutes les 5 s ;
    // la zone correspondante est surlignée le temps de son étape. Désactivable (retenu).
    const [tutoStep, setTutoStep] = useState(-1)
    const [tutoOff, setTutoOff] = useState(false)
    useEffect(() => { try { if (localStorage.getItem('kcd_tuto_off') === '1') setTutoOff(true) } catch { /* ignore */ } }, [])
    const skipTuto = () => { setTutoStep(-1); setTutoOff(true); try { localStorage.setItem('kcd_tuto_off', '1') } catch { /* ignore */ } }

    useEffect(() => {
        // Le serveur refuse le temps réel aux invités : l’accueil leur propose un compte.
        if (hasHydrated && (!isAuthenticated || player?.guest)) router.push('/')
    }, [hasHydrated, isAuthenticated, player?.guest, router])

    useEffect(() => {
        if (isAuthenticated && !player?.guest) actions.connect()
        return () => actions.disconnect()
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [isAuthenticated])

    useEffect(() => {
        actions.setSnapshotHandler((snap) => canvasRef.current?.pushSnapshot(snap))
        return () => actions.setSnapshotHandler(null)
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [])

    useEffect(() => {
        audio.music(match?.status === 'RUNNING' ? 'game' : 'menu')
    }, [match?.status])

    // Auto-effacement des messages (notice de pose + erreurs serveur qui traînaient).
    useEffect(() => {
        if (!notice && !error) return
        const t = setTimeout(() => { setNotice(null); actions.clearError() }, 3000)
        return () => clearTimeout(t)
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [notice, error])

    const running = match?.status === 'RUNNING'
    const finished = match?.status === 'FINISHED' || !!winnerId
    const isHost = useMemo(() => match?.players[0]?.playerId === player?.playerId, [match, player])
    const me = match?.players.find((p) => p.playerId === player?.playerId)
    const iWon = winnerId != null && winnerId === player?.playerId

    // Démarre / rejoue le tuto à chaque nouvelle partie (sauf s'il est désactivé).
    // L'avancement est manuel (bouton « Suivant ») pour laisser apprendre à son rythme.
    useEffect(() => {
        setTutoStep(!running || tutoOff ? -1 : 0)
    }, [running, tutoOff])
    const nextTuto = () => setTutoStep((s) => (s >= TUTO_STEPS.length - 1 ? -1 : s + 1))

    const hlTarget = tutoStep >= 0 ? TUTO_STEPS[tutoStep].target : null
    const tutoMsgs: ChatMessage[] = tutoStep < 0
        ? []
        : TUTO_STEPS.slice(0, tutoStep + 1).map((s, i) => ({ senderId: 'guide', username: 'Le Héraut', text: s.text, ts: i }))

    function place(x: number, y: number) {
        if (!running) return
        setNotice(null)
        if (y < TOP_RESERVED_ROWS) { setNotice('Rangée du haut réservée.'); return }
        const mapDef = getMapDef(match?.mapId)
        const inCorridor = mapIsCorridor(mapDef, x, y)
        const onCorridor = onCorridorOf(selectedTower)
        if (onCorridor && !inCorridor) { setNotice('Le mur se pose sur le couloir.'); return }
        if (!onCorridor && inCorridor) { setNotice('Pas de tour sur le couloir.'); return }
        if (!onCorridor && !inCorridor && !mapIsBuildable(mapDef, x, y)) { setNotice('Impossible de construire ici.'); return }
        const cost = costOf(selectedTower)
        if ((myHud?.gold ?? 0) < cost) { setNotice(`Or insuffisant : il faut ${cost} or.`); return }
        actions.placeTower(selectedTower, x, y)
    }

    // Aperçu de pose : coût, ou « Or insuffisant » (les règles de terrain et la
    // limite de murs sont vérifiées par la scène).
    function placementValidator(type: string): PlacementVerdict {
        const cost = costOf(type)
        return (myHud?.gold ?? 0) < cost ? { ok: false, cost, reason: `Or insuffisant (${cost})` } : { ok: true, cost }
    }

    if (!hasHydrated || !isAuthenticated) return null
    // Le plateau lit le catalogue dès sa création : rien n'est affiché avant.
    if (catalogStatus !== 'ready') {
        return (
            <div className="min-h-screen bg-slate-900 flex flex-col items-center justify-center gap-3">
                <p className="text-white text-xl">
                    {catalogStatus === 'error' ? 'Impossible de charger les données du jeu (serveur injoignable).' : 'Chargement du jeu…'}
                </p>
                {catalogStatus === 'error' && (
                    <button onClick={() => void loadCatalog()} className="kcd-btn text-sm py-1 px-4">Réessayer</button>
                )}
            </div>
        )
    }

    const mapId = match?.mapId ?? pendingMapId
    const bosses = myHud?.bosses ?? []
    const gold = myHud?.gold ?? 0
    const oppRatio = oppHud && oppHud.castleMaxHp > 0 ? Math.max(0, oppHud.castleHp / oppHud.castleMaxHp) : 1

    return (
        <div
            className="royal-multi relative h-screen flex flex-col overflow-hidden text-[#f0e2c4] font-pixel p-2 md:p-3"
            onPointerDown={() => audio.resume()}
            style={{ backgroundImage: "url('/home/saisons.png')", backgroundSize: 'cover', backgroundPosition: 'center' }}
        >
            <div className="absolute inset-0 bg-[#160f08]/70" />


            {!running && <header className="relative z-30 kcd-panel-wood ws-game-header flex items-center justify-between gap-2 mb-2">
                <Brand mode="Versus"/>
                {!connected && <span role="status">Connexion…</span>}
                <span className="ml-auto hidden sm:block">{player?.username}</span>
                <AudioControls/>
                <button onClick={()=>{actions.leave();router.push('/game')}} className="kcd-btn">← Retour</button>
            </header>}

            {/* ---- LOBBY ---- */}
            {!running && !finished && (
                <div className="relative z-10 flex-1 min-h-0 flex items-start justify-center overflow-y-auto">
                    <div className="kcd-panel-titled ws-panel-ornate ws-lobby w-[960px] max-w-[94vw]">
                        <h2 className="kcd-title font-med text-center text-xl mb-4">Duel des royaumes</h2>

                        {!match && (
                            <div className="flex flex-col gap-3">
                                <p className="text-xs text-[#8a6a2c] text-center">
                                    Chacun défend son château. Dépense ton or pour envoyer des ennemis chez
                                    l&apos;adversaire (ça augmente ton revenu). Dernier debout gagne.
                                </p>
                                {error && <p className="text-xs text-[#8a3d12] text-center">⚠ {error}</p>}
                                <div className="flex flex-col gap-1">
                                    <p className="text-[11px] text-[#8a6a2c] text-center">Carte du duel</p>
                                    <MapSelector value={pendingMapId} onChange={setPendingMapId} disabled={!connected} />
                                </div>
                                <button onClick={() => actions.create(pendingMapId)} disabled={!connected} className="kcd-btn kcd-btn--primary font-med text-lg py-2 disabled:opacity-50">
                                    Créer un duel
                                </button>
                                <div className="flex items-center gap-2 text-[#8a6a2c] text-xs">
                                    <span className="flex-1 border-t border-[#c9ae76]" /> ou <span className="flex-1 border-t border-[#c9ae76]" />
                                </div>
                                <div className="flex gap-2">
                                    <input
                                        value={code}
                                        onChange={(e) => setCode(e.target.value.toUpperCase())}
                                        placeholder="CODE"
                                        maxLength={6}
                                        className="war-input flex-1 min-w-0 text-center tracking-widest uppercase"
                                    />
                                    <button onClick={() => actions.join(code)} disabled={!connected || code.length < 4} className="kcd-btn px-4 disabled:opacity-50">
                                        Rejoindre
                                    </button>
                                </div>
                            </div>
                        )}

                        {match && (
                            <div className="flex flex-col gap-4">
                                <RoomCode key={match.code} code={match.code} mapId={match.mapId} />
                                <div className="flex flex-col gap-2">
                                    {match.players.map((p, i) => (
                                        <div key={p.playerId} className="flex items-center justify-between px-3 py-2 rounded bg-[#cdb987] text-[#4a361a]">
                                            <span className="flex items-center gap-2 font-semibold text-sm">
                                                {i === 0 && <Crown size={18} color="#ffda90" />}{p.username}{p.playerId === player?.playerId ? ' (toi)' : ''}
                                            </span>
                                            <span className={`text-xs font-med ${p.ready ? 'text-green-300' : 'text-[#8a3d12]'}`}>
                                                {p.ready ? '✓ Prêt' : 'En attente'}
                                            </span>
                                        </div>
                                    ))}
                                    {match.players.length < match.maxPlayers && (
                                        <div className="px-3 py-2 rounded bg-[#cdb987]/50 text-[#8a6a2c] text-xs text-center italic">
                                            En attente d&apos;un adversaire…
                                        </div>
                                    )}
                                </div>
                                <div className="flex gap-2">
                                    <button aria-pressed={!!me?.ready} disabled={!connected} onClick={() => actions.setReady(!me?.ready)} className={`kcd-btn flex-1 py-2 ${me?.ready ? 'ring-2 ring-green-500' : ''}`}>
                                        {me?.ready ? '✓ Prêt' : 'Je suis prêt'}
                                    </button>
                                    {isHost && (
                                        <button onClick={actions.start} disabled={!connected || !match.canStart} className="kcd-btn kcd-btn--primary flex-1 py-2 font-med disabled:opacity-40">
                                            Démarrer
                                        </button>
                                    )}
                                </div>
                                <button onClick={actions.leave} className="kcd-btn text-xs py-1 opacity-90">Quitter le salon</button>
                            </div>
                        )}
                    </div>
                </div>
            )}

            {/* ---- DUEL EN COURS : plateau plein écran + barre d'action ---- */}
            {running && (
                <div className="battle-hud hud-versus">
                    <BattleHeader mapId={mapId} mode="Versus" player={player?.username}
                        phase={connected?'En combat':'Reconnexion'} wave={myHud?.wave ?? 0} gold={gold}
                        hp={myHud?.castleHp ?? 0} maxHp={myHud?.castleMaxHp ?? 0} income={myHud?.income}>
                        <button onClick={()=>{ actions.leave();router.push('/game') }}>Quitter la partie</button>
                    </BattleHeader>
                    <aside className="hud-side" data-open={sideOpen} onKeyDown={e=>{if(e.key==='Escape')setSideOpen(false)}} data-highlight={hlTarget==='chat'}>
                        <button className="hud-close hud-key" aria-label="Fermer le panneau" onClick={()=>setSideOpen(false)}>×</button>
                            {oppHud && (
                            <aside className={`kcd-panel-titled hud-opponent flex-1 min-h-0 flex flex-col gap-3 overflow-hidden ${hlTarget === 'opponent' ? 'ring-4 ring-yellow-400' : ''}`}>
                                <h3 className="kcd-title font-med text-center text-lg truncate">{oppHud.username}{oppHud.defeated && ' · vaincu'}</h3>
                                <div>
                                    <div className="flex justify-between text-xs text-[#8a6a2c] mb-1"><span>Château</span><span>{oppHud.castleHp}</span></div>
                                    <Gauge hp={oppHud.castleHp} maxHp={oppHud.castleMaxHp}/>
                                </div>
                                <div className="text-center text-xs text-[#8a6a2c]">Vague {oppHud.wave} · {oppHud.score} tués</div>
                                {/* Aperçu live de sa grille (mini-map) : château coloré selon PV,
                                    ennemis par type, tours par type. */}
                                <div className="flex-1 min-h-0 flex items-center justify-center">
                                    <MiniBoard mapId={match?.mapId} enemies={oppHud.enemies} towers={oppHud.towers} castleRatio={oppRatio} className="w-full h-full" />
                                </div>
                                {/* Légende des tours présentes chez l'adversaire → savoir quoi lui envoyer. */}
                                {(() => {
                                    const types = [...new Set((oppHud.towers ?? []).map((t) => t.type))]
                                    return (
                                        <div className="flex flex-wrap gap-x-2 gap-y-0.5 justify-center">
                                            {types.length === 0 ? (
                                                <span className="text-[10px] text-[#8a6a2c] italic">Aucune tour posée</span>
                                            ) : types.map((t) => (
                                                <span key={t} className="inline-flex items-center gap-1 text-[10px] text-[#8a6a2c]">
                                                    <span style={{ width: 8, height: 8, background: TOWER_COLOR[t] ?? '#ccc', display: 'inline-block', borderRadius: 2, border: '1px solid #1a1109' }} />
                                                    {TOWER_LABEL[t] ?? t}
                                                </span>
                                            ))}
                                        </div>
                                    )
                                })()}
                            </aside>
                            )}
                            <ChatPanel connected={connected} messages={[...tutoMsgs, ...chat]} myId={player?.playerId} onSend={actions.sendChat}
                                       onSkipTuto={tutoStep >= 0 ? skipTuto : undefined}
                                       onNextTuto={tutoStep >= 0 ? nextTuto : undefined}
                                       tutoLast={tutoStep === TUTO_STEPS.length - 1}
                                       className="hud-panel" />
                    </aside>
                    <div className="hud-field" data-highlight={hlTarget==='board' || hlTarget==='bonus'}>
                        <div className="royal-board hud-board">
                            <CoopCanvas key={match?.mapId ?? 'desert'} mapId={match?.mapId ?? null} ref={canvasRef} onCellClick={place} selectedTower={selectedTower} placementValidator={placementValidator} />
                            {/* Toast messages, flottant sur le plateau. */}
                            {(notice || error) && (
                                <BoardNotice text={notice ?? `⚠ ${error}`} />
                            )}
                            {/* Bonus : bulle flottante en repli quand le panneau latéral n'est pas affiché. */}
                            {myHud && myHud.pendingBonuses > 0 && (
                                <div className="royal-bonus-strip">
                                    <span className="font-med text-sm text-yellow-300">Bonus{myHud.pendingBonuses > 1 ? ` x${myHud.pendingBonuses}` : ''} !</span>
                                    {BONUSES.map((b) => (
                                        <button key={b.type} disabled={!connected} onClick={() => actions.chooseBonus(b.type)}
                                                className="kcd-btn text-xs">
                                            <RewardIcon type={b.type} /> {b.label}
                                        </button>
                                    ))}
                                </div>
                            )}
                        </div>

                    </div>
                    <Defenses towers={towerSpecs} selected={selectedTower} gold={gold} biome={getMapDef(mapId).biome}
                        highlight={hlTarget==='towers'} onSelect={type=>{audio.play('ui_click',{volume:.5});setSelectedTower(type)}}/>
                    <footer className="hud-foot hud-panel">
                        {bosses.length>0 && <BossBar bosses={bosses} mapId={mapId}/>}
                        <div className="hud-team"><span>Revenu +{myHud?.income ?? 0} · {myHud?.score ?? 0} tués</span>
                            {oppHud && <span>{oppHud.username} · V{oppHud.wave} · {oppHud.castleHp} PV · {oppHud.score} tués</span>}</div>
                    </footer>
                    <button className="hud-more hud-panel" aria-expanded={sideOpen} onClick={()=>setSideOpen(true)}>
                        <span className="hud-full">{tutoStep>=0?'Conseils du Héraut · ':''}Chat · Adversaire</span><span className="hud-short">Chat · Duel</span>
                    </button>
                    <section className="hud-sends hud-panel" aria-label="Envoyer des créatures" data-highlight={hlTarget==='sends'}>
                        <strong>Envoyer</strong>
                        {sends.map(s=>{
                            const label=s.type==='BOSS_WARLORD'?enemyEntry(s.type,mapId).title:(SEND_LABEL[s.type] ?? s.type)
                            return <button className="hud-slot" key={s.type} disabled={!connected || gold<s.cost}
                                title={label+' · '+s.cost+' or · revenu +'+s.income+'/vague'}
                                onClick={()=>actions.sendCreep(s.type)}>
                                <EnemyIcon type={s.type} size={46} mapId={mapId}/>
                                <span>{label}<b data-poor={gold<s.cost}>{s.cost} <em>+{s.income}</em></b></span>
                            </button>
                        })}
                    </section>
                </div>
            )}

            {/* ---- FIN DU DUEL ---- */}
            {finished && (
                <div className="fixed inset-0 z-50 bg-black/75 flex items-center justify-center font-pixel p-4">
                    <div className="kcd-panel-titled royal-end w-[400px] max-w-[92vw] text-center flex flex-col items-center gap-3">
                        {iWon ? <IconeCour index={3} taille={64} /> : <img src="/home/fort.png" alt="" width={64} height={64} />}
                        <h2 className={`font-med text-2xl ${iWon ? 'text-[#3a7a12]' : 'text-[#8a3d12]'}`}>
                            {iWon ? 'Victoire !' : 'Défaite'}
                        </h2>
                        <p className="text-sm text-[#4a361a]">
                            {iWon ? 'Ton château a tenu plus longtemps.' : 'Ton château est tombé le premier.'}
                        </p>
                        {myHud && oppHud && (
                            <p className="text-xs text-[#5a3d16]">
                                Toi : vague {myHud.wave}, {myHud.score} tués — {oppHud.username} : vague {oppHud.wave}, {oppHud.score} tués
                            </p>
                        )}
                        <button onClick={() => { actions.leave(); router.push('/versus') }} className="kcd-btn kcd-btn--primary font-med text-lg py-2 w-full mt-1">
                            Rejouer
                        </button>
                        <button onClick={() => { actions.leave(); router.push('/game') }} className="kcd-btn text-sm py-1 w-full">
                            Retour au menu
                        </button>
                    </div>
                </div>
            )}
        </div>
    )
}
