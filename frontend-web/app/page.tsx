import AuthForm from '@/components/auth/AuthForm'
import AudioControls from '@/components/game/AudioControls'
import WarMap from '@/components/home/WarMap'
import KingdomTitle from '@/components/home/KingdomTitle'

export default function HomePage() {
    return (
        <main className="royal-home sky-home sky-opening">
            <div className="sky-world"><WarMap intro /></div>
            <KingdomTitle />
            <div className="royal-audio"><AudioControls /></div>
            <div className="sky-entry">
                <AuthForm />
            </div>
        </main>
    )
}
