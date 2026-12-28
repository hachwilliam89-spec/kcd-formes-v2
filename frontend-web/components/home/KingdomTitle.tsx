import Image from 'next/image'

export default function KingdomTitle() {
    return (
        <h1 className="royal-title" aria-label="War Seasons">
            <span>War</span>
            <Image src="/brand/logo.webp" alt="" width={360} height={397} unoptimized preload />
            <span>Seasons</span>
        </h1>
    )
}
