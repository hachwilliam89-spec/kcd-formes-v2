'use client'

import Link from 'next/link'
import { useState } from 'react'
import { audio } from '@/lib/audio'
import KingdomTitle from '../home/KingdomTitle'
import WarMap, { navigateCommands } from '../home/WarMap'
import Overlay from './Overlay'
import AudioControls from './AudioControls'
import Arsenal from './Arsenal'
import Bestiary from './Bestiary'
import MapSelector from './MapSelector'

type Props = {
    player?: string
    /** Joue sans compte : le menu propose d’en créer un au lieu de déconnecter. */
    guest?: boolean
    mapId: string
    onMap: (id: string) => void
    onStart: () => void
    loading: boolean
    error?: string
    onLogout: () => void
    onRanking?: () => void
}

function Icon({ index }: { index: number }) {
    return <i className="sky-icon" aria-hidden style={{ backgroundPositionX: (index*100/11)+'%' }} />
}

export default function KingdomMenu({ player, guest, mapId, onMap, onStart, loading, error, onLogout, onRanking }: Props) {
    const [atlas, setAtlas] = useState(false)
    const [book, setBook] = useState<'Arsenal' | 'Bestiaire' | null>(null)
    return (
        <main className="royal-home sky-home" onPointerDown={() => { audio.resume(); audio.music('menu') }}
            onKeyDown={e => { if (atlas && !loading && e.key === 'Escape' && !(e.target as Element).closest('dialog')) setAtlas(false) }}>
            <div className="sky-world">
                <WarMap />
                {atlas && (
                    <MapSelector atlas value={mapId} onChange={onMap} disabled={loading}>
                        {error && <p role="alert">{error}</p>}
                        <button className="kcd-btn kcd-btn--primary" disabled={loading} onClick={onStart}>
                            {loading ? 'Création…' : 'Défendre le château'}
                        </button>
                    </MapSelector>
                )}
            </div>
            <KingdomTitle />
            <div className="royal-audio">
                {guest ? (
                    <Link className="sky-exit" href="/"><Icon index={7} />Créer un compte</Link>
                ) : (
                    <button className="sky-exit" onClick={onLogout} aria-label="Déconnexion" title="Déconnexion">
                        <Icon index={7} /><span>{player || 'Déconnexion'}</span>
                    </button>
                )}
                <AudioControls />
            </div>
            {atlas ? (
                <button className="sky-back" autoFocus disabled={loading} onClick={() => setAtlas(false)}>
                    <Icon index={6} /> Menu
                </button>
            ) : (
                <>
                    <div className="sky-entry">
                        <nav onKeyDown={navigateCommands} className="royal-modes" aria-label="Modes de jeu">
                            <button onClick={() => setAtlas(true)}>Survie solo</button>
                            <Link href="/coop">Coopération</Link>
                            <Link href="/versus">Versus</Link>
                        </nav>
                    </div>
                    <nav className="sky-links" aria-label="Cour du château">
                        {onRanking && <button onClick={onRanking}><Icon index={3} /><span>Classement</span></button>}
                        <button onClick={() => setBook('Bestiaire')}><Icon index={4} /><span>Bestiaire</span></button>
                        <button onClick={() => setBook('Arsenal')}><Icon index={5} /><span>Arsenal</span></button>
                    </nav>
                    {book && (
                        <Overlay label={book} onDismiss={() => setBook(null)}>
                            <div className="kcd-panel-titled royal-dialog" data-book={book}>
                                <button className="royal-close" onClick={() => setBook(null)} aria-label="Fermer">×</button>
                                <h2 className="kcd-title">{book}</h2>
                                {book === 'Arsenal' ? <Arsenal /> : <Bestiary mapId={mapId} />}
                            </div>
                        </Overlay>
                    )}
                </>
            )}
        </main>
    )
}
