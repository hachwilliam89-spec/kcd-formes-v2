export interface RankingEntry {
    rank: number
    username: string
    bestWave: number
}

export interface RankingData {
    top: RankingEntry[]
    /** Null pour un invité, ou tant que le joueur n'a atteint aucune vague. */
    me: RankingEntry | null
    /** Nombre de joueurs classés, au-delà du haut du tableau. */
    total: number
}

export const RANKING_SIZE = 20

/** Place du joueur, toujours visible, puis les premiers dans une liste qui défile. */
export default function Ranking({ top, me, total, username, guest }: RankingData & { username?: string; guest?: boolean }) {
    if (top.length === 0) return <p>Aucun score sur cette carte pour l’instant.</p>
    return (
        <>
            <p className="royal-rank-me">
                {me ? (
                    <>
                        <span>{`Toi : ${me.rank === 1 ? '1er' : `${me.rank}e`} sur ${total}`}</span>
                        <span>vague {me.bestWave}</span>
                    </>
                ) : guest ? 'Crée un compte pour entrer au classement.' : 'Repousse une vague pour entrer au classement.'}
            </p>
            {/* tabIndex : la liste défile aussi au clavier. */}
            <ol className="royal-rank-list" tabIndex={0} aria-label="Meilleurs joueurs">
                {top.map((entry) => (
                    <li key={entry.rank} aria-current={entry.username === username || undefined}>
                        <span><b>#{entry.rank}</b> {entry.username}</span>
                        <span>vague {entry.bestWave}</span>
                    </li>
                ))}
            </ol>
        </>
    )
}
