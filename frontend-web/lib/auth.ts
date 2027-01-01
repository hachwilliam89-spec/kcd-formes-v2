import api from './api'

interface AuthResponse {
    token: string
    playerId: string
    username: string
    guest: boolean
}

export async function register(
    username: string,
    email: string,
    password: string
): Promise<AuthResponse> {
    const { data } = await api.post<AuthResponse>('/api/v1/auth/register', {
        username,
        email,
        password,
    })
    return data
}

export async function login(
    username: string,
    password: string
): Promise<AuthResponse> {
    const { data } = await api.post<AuthResponse>('/api/v1/auth/login', {
        username,
        password,
    })
    return data
}

/** « Essayer sans compte » : ouvre une session d’invité. */
export async function playAsGuest(): Promise<AuthResponse> {
    const { data } = await api.post<AuthResponse>('/api/v1/auth/guest')
    return data
}

/**
 * L’invité connecté crée un compte et garde sa progression. Renvoie null si sa session a
 * expiré : il n’y a plus rien à garder, l’appelant passe alors par l’inscription normale.
 */
export async function createAccountFromGuest(
    username: string,
    email: string,
    password: string
): Promise<AuthResponse | null> {
    const { status, data } = await api.post<AuthResponse>('/api/v1/auth/guest/account',
        { username, email, password },
        { validateStatus: code => (code >= 200 && code < 300) || code === 401 })
    return status === 401 ? null : data
}
