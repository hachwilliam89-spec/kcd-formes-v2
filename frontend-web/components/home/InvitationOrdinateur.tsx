'use client'

import Image from 'next/image'
import { useState } from 'react'
import { audio } from '@/lib/audio'
import Overlay from '../game/Overlay'

/** Renvoie le message à afficher, vide quand le partage du téléphone suffit. */
async function partagerLeLien(): Promise<string> {
    const adresse = window.location.origin
    if (navigator.share) {
        // Refermer le partage sans rien choisir rejette la promesse : ce n'est pas une erreur.
        await navigator.share({ title: 'War Seasons', url: adresse }).catch(() => undefined)
        return ''
    }
    try {
        await navigator.clipboard.writeText(adresse)
        return 'Lien copié : ouvre-le sur ton ordinateur.'
    } catch {
        return `Sur ton ordinateur, ouvre ${window.location.host}`
    }
}

/**
 * Les téléphones et tablettes ouvrent Phaser (ADR 0004) : ce message leur montre la version
 * principale. La feuille de style le réserve aux écrans tactiles, car un ordinateur sans
 * WebGL 2 arrive sur le même accueil.
 */
export default function InvitationOrdinateur() {
    const [ouverte, setOuverte] = useState(false)
    const [message, setMessage] = useState('')

    function ouvrir() {
        audio.play('ui_click', { volume: 0.5 })
        setMessage('')
        setOuverte(true)
    }

    return (
        <>
            <button type="button" className="invitation-ordinateur" onClick={ouvrir}>
                <Image src="/home/version-ordinateur-vignette.webp" alt="" width={320} height={180} unoptimized />
                <span>
                    <strong>La version principale se joue sur ordinateur</strong>{' '}
                    <em>Voir le jeu</em>
                </span>
            </button>
            {ouverte && (
                <Overlay label="Version ordinateur" onDismiss={() => setOuverte(false)}>
                    <div className="royal-dialog invitation-fenetre">
                        <h2 className="kcd-title">Sur ordinateur</h2>
                        <Image src="/home/version-ordinateur.webp" width={1280} height={720} unoptimized
                            alt="Partie en solo dans le duché de Solkar, sur la version ordinateur" />
                        <p>La version principale de War Seasons, en pixel art en 2.5D avec des décors en relief. Ouvre la même adresse sur ton ordinateur.</p>
                        <div className="invitation-actions">
                            <button type="button" className="kcd-btn kcd-btn--primary" onClick={async () => setMessage(await partagerLeLien())}>M’envoyer le lien</button>
                            <button type="button" className="kcd-btn" onClick={() => setOuverte(false)}>Continuer ici</button>
                        </div>
                        <p role="status">{message}</p>
                    </div>
                </Overlay>
            )}
        </>
    )
}
