/** Planche commune au menu et aux bilans, dans l’ordre de scripts/ui-kit.mjs. */
export default function IconeCour({ index, taille, libelle }: { index: number, taille: number, libelle?: string }) {
    return <i className="sky-icon" aria-hidden={!libelle} aria-label={libelle} role={libelle ? 'img' : undefined}
              style={{ width: taille, height: taille, backgroundPositionX: `${index * 100 / 11}%` }} />
}
