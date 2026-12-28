import Image from 'next/image'

const art: Record<string, string> = {
    GOLD_INJECTION: 'tresor',
    CASTLE_REPAIR: 'fort',
    TOWER_REPAIR: 'atelier',
}

export default function RewardIcon({ type }: { type: string }) {
    return <Image alt="" width={48} height={48} src={`/home/${art[type] ?? 'tresor'}.png`} className="royal-relic" unoptimized />
}
