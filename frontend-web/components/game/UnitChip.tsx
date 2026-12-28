// Tuile d'unité de la barre d'action (façon toolbar de TD : Bloons/Kingdom Rush).
// Gros sprite dans une case sombre en haut, coût avec la pièce en bas, sélection
// illuminée. income = petit badge « +N » (envois). affordable=false → coût en rouge.
// disabled → non cliquable + estompé (envoi trop cher). Une tour trop chère reste
// cliquable (coût rouge) pour pouvoir la sélectionner et voir sa portée.
import type { ReactNode } from 'react'

export function UnitChip({
    icon, label, cost, income, affordable = true, selected, disabled, onClick, title, badge, hotkey,
}: {
    icon: ReactNode
    label: string
    cost: number
    income?: number
    affordable?: boolean
    selected?: boolean
    disabled?: boolean
    onClick: () => void
    title?: string
    // Badge en haut à gauche (ex. « 🔒V10 » pour une tour verrouillée en solo).
    badge?: string
    // Raccourci clavier rappelé en haut à droite (ex. « 1 ») — si pas de badge de revenu.
    hotkey?: string
}) {
    return (
        <button
            onClick={onClick}
            disabled={disabled}
            title={title}
            aria-label={label}
            aria-pressed={selected}
            className={`royal-chip relative flex flex-col items-center w-[54px] rounded-md border overflow-hidden transition-transform active:scale-95 hover:brightness-110 ${
                selected ? 'border-yellow-400' : 'border-[#6b4a24]'
            } ${disabled ? 'opacity-45' : ''}`}
            style={{ boxShadow: selected ? '0 0 0 2px #f2c94c, 0 2px 5px rgba(0,0,0,.45)' : '0 2px 3px rgba(0,0,0,.4)' }}
        >
            <span
                className="relative w-full h-[42px] flex items-center justify-center"
                style={{ background: 'radial-gradient(circle at 50% 35%, #3c2d16, #201709)' }}
            >
                {icon}
                {badge && (
                    <span
                        className="absolute top-0.5 left-0.5 text-[9px] font-med text-yellow-200 leading-none px-1 rounded-sm"
                        style={{ background: 'rgba(0,0,0,.6)' }}
                    >
                        {badge}
                    </span>
                )}
                {hotkey && income == null && (
                    <span
                        className="absolute top-0.5 right-0.5 font-read text-[10px] font-bold text-[#f0e2c4] leading-none px-1 py-px rounded-sm"
                        style={{ background: 'rgba(0,0,0,.55)' }}
                        aria-hidden
                    >
                        {hotkey}
                    </span>
                )}
                {income != null && (
                    <span
                        className="absolute top-0.5 right-0.5 text-[10px] font-med text-green-300 leading-none px-1 rounded-sm"
                        style={{ background: 'rgba(0,0,0,.55)' }}
                    >
                        +{income}
                    </span>
                )}
            </span>
            {/* Fond clair opaque : --ws-text reste brun, alors que les bruns en dur sont
                éclaircis dans les panneaux sombres (globals.css, « Surfaces »). */}
            <span
                className="w-full flex items-center justify-center gap-1 py-[3px]"
                style={{ background: '#e0cf9e', borderTop: '1px solid #6b4a24' }}
            >
                <img src="/sprites/ui/icon_gold.png" alt="" aria-hidden style={{ height: 13, imageRendering: 'pixelated' }} />
                <span className={`font-read font-bold text-[13px] leading-none ${affordable ? 'text-[var(--ws-text)]' : 'text-red-800'}`}>{cost}</span>
            </span>
        </button>
    )
}
