import Image from 'next/image'

export default function KingdomTitle() {
    return (
        <h1 className="sky-title">
            <Image src="/home/war-seasons.png" alt="War Seasons" width={362} height={48} unoptimized preload />
            <Image src="/brand/logo.webp" alt="" width={360} height={397} unoptimized preload />
            <span aria-hidden />
        </h1>
    )
}
