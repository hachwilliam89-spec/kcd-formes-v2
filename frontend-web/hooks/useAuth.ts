import { useRouter } from 'next/navigation'
import { useAuthStore } from '@/store/authStore'
import { useGameStore } from '@/store/gameStore'
import { useGame } from '@/hooks/useGame'
import { createAccountFromGuest, login, playAsGuest, register } from '@/lib/auth'

export function useAuth() {
    const router = useRouter()
    const { setAuth, logout, isAuthenticated, player } = useAuthStore()
    const { createGame } = useGame()

    async function handleLogin(username: string, password: string) {
        const data = await login(username, password)
        setAuth(data.token, { playerId: data.playerId, username: data.username })
        router.push('/game')
    }

    async function handleRegister(username: string, email: string, password: string) {
        const upgraded = player?.guest ? await createAccountFromGuest(username, email, password) : null
        const data = upgraded ?? await register(username, email, password)
        setAuth(data.token, { playerId: data.playerId, username: data.username })
        router.push('/game')
    }

    /** Un appui mène droit à une survie : le visiteur découvre le jeu avant les menus. */
    async function handleGuest() {
        const data = await playAsGuest()
        setAuth(data.token, { playerId: data.playerId, username: data.username, guest: true })
        // La partie gardée par l’appareil peut être celle d’un ancien compte.
        useGameStore.getState().reset()
        await createGame('desert')
        router.push('/game')
    }

    function handleLogout() {
        logout()
        // Purge aussi l'état de jeu : gameId est persisté dans localStorage
        // (reprise après F5, voir gameStore.partialize) — sans ce reset, une
        // reconnexion reprendrait silencieusement la partie de la session
        // précédente, y compris après un changement de compte.
        useGameStore.getState().reset()
        router.push('/')
    }

    return { handleLogin, handleRegister, handleGuest, handleLogout, isAuthenticated, player }
}
