'use client'

import { useEffect, useRef, type ReactNode } from 'react'

/** Fenêtre au-dessus du plateau et de l’écran de défaite, avec gestion native du focus. */
export default function Overlay({ label, onDismiss, children }: {
    label: string
    onDismiss: () => void
    children: ReactNode
}) {
    const ref = useRef<HTMLDialogElement>(null)
    useEffect(() => {
        const dialog = ref.current
        dialog?.showModal()
        return () => dialog?.close()
    }, [])
    return (
        <dialog ref={ref} aria-label={label} className="royal-overlay" onCancel={onDismiss}
            onClick={event => { if (event.target === event.currentTarget) onDismiss() }}>
            {children}
        </dialog>
    )
}
