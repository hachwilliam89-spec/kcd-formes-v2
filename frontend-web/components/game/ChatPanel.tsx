'use client'

// Panneau de chat du multi (occupe la marge latérale sur écran large). Fil de
// messages + saisie. Voir MatchStompController /match/{id}/chat.
import { MessageSquare, ScrollText, Send } from 'lucide-react'
import { useEffect, useRef, useState } from 'react'

export type ChatMessage = { senderId: string; username: string; text: string; ts: number }

export function ChatPanel({
    messages, myId, onSend, className = '', connected = true, onSkipTuto, onNextTuto, tutoLast,
}: {
    messages: ChatMessage[]
    myId?: string
    onSend: (text: string) => void
    className?: string
    connected?: boolean
    // Fournis tant que le tuto est en cours : couper (skip) / avancer à son rythme.
    onSkipTuto?: () => void
    onNextTuto?: () => void
    tutoLast?: boolean
}) {
    const [text, setText] = useState('')
    const [expanded, setExpanded] = useState(false)
    const listRef = useRef<HTMLDivElement>(null)

    // Défile en bas à chaque nouveau message.
    useEffect(() => {
        listRef.current?.scrollTo({ top: listRef.current.scrollHeight })
    }, [messages, expanded])

    const submit = () => {
        const t = text.trim()
        if (!t || !connected) return
        onSend(t)
        setText('')
    }

    return (
        <>
            <button className="royal-chat-toggle kcd-btn" aria-expanded={expanded} onClick={() => setExpanded(!expanded)}>
                <MessageSquare size={15} />{expanded ? 'Fermer' : 'Chat'}
            </button>
            <div onKeyDown={e => { if (e.key === 'Escape') setExpanded(false) }} className={`royal-chat kcd-panel-titled flex flex-col min-h-0 ${className}`}>
                <div className="relative flex items-center justify-center mb-2 shrink-0">
                    <h3 className="kcd-title font-med text-center text-base">Chat</h3>
                    {onSkipTuto && (
                        <button onClick={onSkipTuto} className="absolute right-0 text-[11px] text-[#7a5320] hover:underline">
                            Passer le tuto ✕
                        </button>
                    )}
                </div>
                <div ref={listRef} className="flex-1 min-h-0 overflow-y-auto flex flex-col gap-1 text-xs pr-1">
                    {messages.length === 0 && (
                        <p className="text-[#8a6a2c] text-center italic mt-2">Aucun message pour l&apos;instant.</p>
                    )}
                    {messages.map((m, i) => {
                        // Messages du « Héraut » (tuto) : présentation distincte, comme un PNJ. Fond
                        // clair opaque, donc --ws-text plutôt qu'un brun éclairci par globals.css.
                        if (m.senderId === 'guide') {
                            return (
                                <div key={i} className="rounded px-2 py-1 my-0.5 text-[var(--ws-text)]" style={{ background: '#e6d6ab', borderLeft: '3px solid #b08a3c' }}>
                                    <span className="font-semibold"><ScrollText className="inline" size={16} /> {m.username}</span>
                                    <span> : {m.text}</span>
                                </div>
                            )
                        }
                        const mine = m.senderId === myId
                        return (
                            <div key={i} className={mine ? 'text-right' : ''}>
                                <span className="font-semibold text-[#7a5320]">{mine ? 'Toi' : m.username}</span>
                                <span className="text-[#43310f]"> : {m.text}</span>
                            </div>
                        )
                    })}
                </div>
                {onNextTuto && (
                    <button onClick={onNextTuto} className="kcd-btn text-sm py-1.5 mt-2 shrink-0 ring-1 ring-yellow-400/60">
                        {tutoLast ? 'Compris ✓' : 'Suivant →'}
                    </button>
                )}
                <div className="flex gap-1 mt-2 shrink-0">
                    <input
                        value={text}
                        onChange={(e) => setText(e.target.value)}
                        onKeyDown={(e) => { if (e.key === 'Enter') submit() }}
                        maxLength={300}
                        aria-label="Message"
                        placeholder={connected ? "Message…" : "Reconnexion…"}
                        className="flex-1 min-w-0 px-2 py-1 rounded bg-[#f5e8c6] text-[#43310f] text-xs"
                    />
                    <button onClick={submit} disabled={!connected || !text.trim()} className="kcd-btn text-xs px-3" aria-label="Envoyer"><Send size={15} /></button>
                </div>
            </div>
        </>
    )
}
