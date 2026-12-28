import AuthForm from '@/components/auth/AuthForm'
import AudioControls from '@/components/game/AudioControls'
import WarMap from '@/components/home/WarMap'
import KingdomTitle from '@/components/home/KingdomTitle'

export default function HomePage() {
    return (
        <main className="royal-home font-pixel">
            <WarMap />
            <KingdomTitle />
            <div className="royal-audio"><AudioControls /></div>
            <div className="royal-entry">
                <p>Défends ton royaume en tout temps, en tout lieu.</p>
                <AuthForm />
            </div>
        </main>
    )
}
