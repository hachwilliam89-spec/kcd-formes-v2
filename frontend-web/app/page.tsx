import AuthForm from '@/components/auth/AuthForm'
import AudioControls from '@/components/game/AudioControls'
import WarMap from '@/components/home/WarMap'
import KingdomTitle from '@/components/home/KingdomTitle'
import InvitationOrdinateur from '@/components/home/InvitationOrdinateur'

// JEU_ORDINATEUR change sans reconstruire le site (workflow « Version du jeu ») : elle se lit
// à chaque visite, pas à la construction.
export const dynamic = 'force-dynamic'

export default function HomePage() {
    const godotSurOrdinateur = process.env.JEU_ORDINATEUR === 'godot'
    return (
        <main className="royal-home sky-home sky-opening">
            <div className="sky-world"><WarMap intro /></div>
            <KingdomTitle />
            <div className="royal-audio"><AudioControls /></div>
            <div className="sky-entry">
                <AuthForm />
            </div>
            {godotSurOrdinateur && <InvitationOrdinateur />}
        </main>
    )
}
