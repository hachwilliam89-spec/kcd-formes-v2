'use client'

import { forwardRef, useEffect, useImperativeHandle, useRef } from 'react'
import Phaser from 'phaser'
import type { TerrainForecast } from './seasons'
import { GameScene, EnemySnapshot, TowerData, TickSnapshot, PlacementVerdict } from './GameScene'

interface GameCanvasProps {
    castleHp: number
    castleMaxHp: number
    terrainForecast?: TerrainForecast
    towers: TowerData[]
    onCellClick: (x: number, y: number) => void
    // Type de tour sélectionné → aperçu de pose (case verte/rouge + cercle de
    // portée) qui suit le curseur. null = aucun aperçu (ex. pendant le combat).
    selectedTower?: string | null
    // Tour posée sélectionnée (id) : coins dorés + portée réelle sur le plateau,
    // même sélection que la carte de tour du panneau. null = aucune.
    selectedTowerId?: string | null
    previewUpgrade?: boolean
    // Inspection des tours posées au survol (éclaircie + cadre + portée). La page
    // la coupe quand un clic sur une tour ne ferait rien (combat, fin de partie).
    inspectEnabled?: boolean
    // Règles de pose de la page (or, limite de murs…) → l'aperçu affiche le coût
    // ou la raison exacte d'un refus.
    placementValidator?: (type: string, x: number, y: number) => PlacementVerdict
    // PV / destructions des tours pendant une vague (siège) — carte de tour à jour en combat.
    onTowersLive?: (towers: TowerData[]) => void
    // Map active (tracé + biome). Changer de map = remonter le canvas (key côté page).
    mapId?: string | null
}

export interface GameCanvasHandle {
    playWave: (
        ticks: TickSnapshot[],
        onTick?: (castleHp: number, enemies: EnemySnapshot[]) => void,
        onComplete?: () => void,
        unseenEnemyTypes?: Set<string>,
        onNeedTutorial?: (type: string) => void,
    ) => void
    setPaused: (paused: boolean) => void
    resumeWave: () => void
}

const GameCanvas = forwardRef<GameCanvasHandle, GameCanvasProps>(function GameCanvas(
    {
        castleHp, castleMaxHp, towers, onCellClick, selectedTower = null, selectedTowerId = null, previewUpgrade = false, inspectEnabled = false,
        placementValidator, onTowersLive, mapId = null, terrainForecast,
    },
    ref
) {
    const gameRef = useRef<Phaser.Game | null>(null)
    const sceneRef = useRef<GameScene | null>(null)

    useEffect(() => {
        if (gameRef.current) return

        const scene = new GameScene()
        if (mapId) scene.setActiveMap(mapId)   // AVANT le boot : create() rend la bonne map
        // Outil de dev : ?perf=1 dans l'URL affiche fps / temps CPU par image.
        if (new URLSearchParams(window.location.search).has('perf')) scene.enablePerfOverlay()
        sceneRef.current = scene

        gameRef.current = new Phaser.Game({
            type: Phaser.AUTO,
            parent: 'phaser-container',
            backgroundColor: '#0f172a',
            scene: scene,
            pixelArt: true, // scaling au plus proche voisin : sprites nets même redimensionnés
            // Responsive : le jeu est rendu en 800×600 puis MIS À L'ÉCHELLE pour
            // remplir le conteneur en gardant le ratio (Phaser convertit tout seul
            // les coordonnées de pointeur → pas de changement dans handleCellClick).
            scale: {
                mode: Phaser.Scale.FIT,
                autoCenter: Phaser.Scale.CENTER_BOTH,
                width: 800,
                height: 640,   // 20×16 cases (grille agrandie d'1 rangée tampon)
            },
        })

        return () => {
            gameRef.current?.destroy(true)
            gameRef.current = null
        }
        // Montage unique : un changement de map remonte le composant (key={mapId} côté page).
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, [])

    // Ré-attache le callback à chaque changement : sinon le scene Phaser garde
    // pour toujours la closure du tout premier rendu (donc le tower type
    // sélectionné au montage, ex. 'ARCHER'), peu importe ce que l'utilisateur
    // choisit ensuite dans le panneau — d'où des tours posées avec le mauvais
    // type/coût/portée à chaque clic sur la grille.
    useEffect(() => {
        if (!sceneRef.current) return
        sceneRef.current.setOnCellClick(onCellClick)
    }, [onCellClick])

    useEffect(() => {
        if (sceneRef.current) {
            sceneRef.current.drawTowers(towers)
        }
    }, [towers])

    // Aperçu de pose : suit le type sélectionné (null pendant le combat → masqué).
    useEffect(() => {
        sceneRef.current?.setBuildPreview(selectedTower)
    }, [selectedTower])

    // Survol / sélection des tours posées. Appelables avant la fin du boot : la
    // scène mémorise l'état et le dessine dès que ses calques existent.
    useEffect(() => {
        sceneRef.current?.setTowerInspect(inspectEnabled)
    }, [inspectEnabled])

    useEffect(() => {
        sceneRef.current?.setSelectedTower(selectedTowerId, previewUpgrade)
    }, [selectedTowerId, previewUpgrade])

    // Ré-attachés à chaque changement (même raison que onCellClick) : le
    // validateur capture l'or et les tours du dernier rendu.
    useEffect(() => {
        sceneRef.current?.setPlacementValidator(placementValidator)
    }, [placementValidator])

    useEffect(() => {
        sceneRef.current?.setOnTowersLive(onTowersLive)
    }, [onTowersLive])

    useEffect(() => { sceneRef.current?.setTerrainForecast(terrainForecast) }, [terrainForecast, mapId])

    useEffect(() => {
        sceneRef.current?.setCastleHealth(castleHp, castleMaxHp)
    }, [castleHp, castleMaxHp, mapId])

    useImperativeHandle(ref, () => ({
        playWave: (ticks, onTick, onComplete, unseenEnemyTypes, onNeedTutorial) => {
            // Scène indisponible (ex. remontage à chaud en dev) : signaler quand
            // même la fin, sinon l'appelant attend un onComplete qui ne viendra
            // jamais et l'UI reste verrouillée en "combat en cours" (voir
            // handleStartWave) — le résultat de la vague, lui, est déjà acquis
            // côté serveur.
            if (!sceneRef.current) {
                onComplete?.()
                return
            }
            sceneRef.current.playWave(ticks, onTick, onComplete, unseenEnemyTypes, onNeedTutorial)
        },
        setPaused: paused => {
            const scene = sceneRef.current?.scene
            if (paused) scene?.pause()
            else scene?.resume()
        },
        resumeWave: () => sceneRef.current?.resumeWave(),
    }))

    return <div id="phaser-container" className="w-full h-full" />
})

export default GameCanvas
