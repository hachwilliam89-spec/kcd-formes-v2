'use client'

import { useState } from 'react'
import { Check, Copy } from 'lucide-react'
import { useCatalog } from '@/store/catalogStore'
import { MAP_THEMES } from './seasons'

export default function RoomCode({ code, mapId }: { code: string; mapId?: string | null }) {
    const [status, setStatus] = useState<'idle' | 'copied' | 'manual'>('idle')
    const { maps } = useCatalog()
    const map = maps.find(m => m.id === mapId)
    async function copy() {
        try {
            await navigator.clipboard.writeText(code)
            setStatus('copied')
        } catch {
            setStatus('manual')
        }
    }
    return (
        <div className="room-code">
            {map && <div className="room-terrain" style={{ backgroundImage: "linear-gradient(#12112444,#101c22de), url('/sprites/thumbs/" + map.id + ".webp')" }}>
                <small>{MAP_THEMES[map.id]?.season}</small>
                <h3>{map.name}</h3>
            </div>}
            <div>
                <p>Code d’invitation</p>
                <code>{code}</code>
                <button type="button" className="kcd-btn" onClick={copy}>
                    {status === 'copied' ? <Check size={16} /> : <Copy size={16} />}
                    {status === 'copied' ? 'Copié' : 'Copier'}
                </button>
                <p role="status">{status === 'manual' ? 'Sélectionne le code et copie-le pour inviter un ami.' : ''}</p>
            </div>
        </div>
    )
}
