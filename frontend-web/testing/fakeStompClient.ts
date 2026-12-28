import type { IMessage, StompConfig } from '@stomp/stompjs'

type Handler = (message: IMessage) => void

/**
 * Double du client STOMP : aucun réseau, le test joue le rôle du serveur.
 * Remplace `Client` par vi.mock('@stomp/stompjs').
 */
export class FakeStompClient {
    /** Clients créés depuis le dernier reset, dans l'ordre. */
    static instances: FakeStompClient[] = []

    static get last(): FakeStompClient {
        const client = FakeStompClient.instances.at(-1)
        if (!client) throw new Error('Aucun client STOMP créé')
        return client
    }

    readonly published: { destination: string; body: unknown }[] = []
    readonly subscriptions = new Map<string, Handler>()
    connected = false
    activations = 0
    deactivations = 0
    forcedDisconnections = 0

    constructor(readonly config: StompConfig) {
        FakeStompClient.instances.push(this)
    }

    activate() {
        this.activations++
    }

    async deactivate() {
        this.deactivations++
    }

    forceDisconnect() {
        this.forcedDisconnections++
    }

    subscribe(destination: string, handler: Handler) {
        this.subscriptions.set(destination, handler)
        return {
            id: destination,
            // Une fois réabonné, l'ancien abonnement ne doit pas couper le nouveau.
            unsubscribe: () => {
                this.requireConnection()
                if (this.subscriptions.get(destination) === handler) this.subscriptions.delete(destination)
            },
        }
    }

    publish({ destination, body }: { destination: string; body: string }) {
        this.requireConnection()
        this.published.push({ destination, body: JSON.parse(body) })
    }

    /** Comme le vrai client : toute commande hors connexion lève une exception. */
    private requireConnection() {
        if (!this.connected) throw new TypeError('There is no underlying STOMP connection')
    }

    /** Le serveur accepte la connexion. */
    acceptConnection() {
        this.connected = true
        this.config.onConnect?.({} as never)
    }

    /** La connexion tombe : les abonnements meurent avec elle. */
    dropConnection() {
        this.connected = false
        this.subscriptions.clear()
        this.config.onWebSocketClose?.({})
    }

    /** Le serveur envoie un message ; échoue si le client n'écoute pas ce canal. */
    receive(destination: string, body: unknown) {
        const handler = this.subscriptions.get(destination)
        if (!handler) throw new Error(`Aucun abonnement à ${destination}`)
        handler({ body: JSON.stringify(body) } as IMessage)
    }
}
