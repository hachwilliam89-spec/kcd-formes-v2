import { boards, directions, stepCell, type Direction } from './controls'
import { bossVariant } from './boss'
import { prepareDragon, poseDragon } from './dragon'
import { combatStep, travelLeft, actors, enemyFrames, enemyKey, enemyTexture, firstAttack, levitation, variantFor, type Siege } from './siege'
import { SiegeFx } from './SiegeFx'
import { type Scenery, SCENERY_FRAMES } from './scenery'
import { paintScenery } from './sceneryArt'
import { attackTargets } from './attackTargets'
import { BattleFx } from './BattleFx'
import { frames, height, towerPose, towerTexture, weaponOffset, width } from './towerArt'
import { paintCanopy, paintLandscape } from './landscape'
import { damageStage, duchyTexture, DUCHY_FRAMES } from './duchy'
import { paintPortal, FORT_WIDTH, FORT_HEIGHT, PORTAL_FRAMES } from './castles'
import type { TerrainSnapshot, TerrainForecast } from './seasons'
import Phaser from 'phaser'
import type { Cell } from './constants'
import { TOP_RESERVED_ROWS } from './constants'
import { mapIsCorridor, mapIsBuildable, mapPathDir, mapLaneStarts, mapCastle } from './maps'
import { getMaps, getMapDef, getTowerSpec, towerRangeAt, getSeasonalRules, floodWavesLabel } from '@/store/catalogStore'
import { audio, Sfx } from '@/lib/audio'

// Association effet visuel d'impact → bruitage, avec un intervalle mini (ms) pour
// éviter de superposer 10 sons identiques quand une AOE touche plein d'ennemis.
const IMPACT_SFX: Record<string, { sfx: Sfx; gap: number; vol?: number }> = {
    explosion: { sfx: 'catapult_impact', gap: 60 }, // impact catapulte = thud de rocher
    destroy: { sfx: 'tower_destroy', gap: 60, vol: 1 }, // son propre, distinct de la catapulte
    bigboom: { sfx: 'explosion', gap: 40 }, // chute du château = explosion (synthèse)
    // 'fireball' (impact magique du Mage) : PAS de son d'impact — c'est le
    // crépitement de flamme continu (shoot_mage) qui porte le Mage. Un impact
    // ici rajoutait un "pop" sec cadencé.
    heavy: { sfx: 'impact_hit', gap: 70 },
    frost: { sfx: 'frost_impact', gap: 200, vol: 0.9 }, // impact = sort "epic"
    // 'firearrow' (flèche du château qui touche) : pas de son d'impact — c'est le
    // sifflement au tir (shoot_arrow) qui porte l'action.
}

// Pitch du gémissement de mort selon le gabarit : gros ennemis = voix plus grave
// (rate < 1), petits = plus aiguë. Donne de la variété avec un seul asset.
const DEATH_PITCH: Record<string, number> = {
    GOBLIN: 1.18, SAPEUR: 1.12, ORC: 1.0, DARK_KNIGHT: 0.95,
    CHARIOT: 0.95, TROLL: 0.82, BOSS_WARLORD: 0.68,
}

const CELL_SIZE = 40
const GRID_WIDTH = 20
const GRID_HEIGHT = 16   // 15 rangées jouables + 1 rangée tampon en haut (voir TOP_RESERVED_ROWS)
const TICK_DELAY_MS = 120

export interface TowerData {
    id: string
    type: 'ARCHER' | 'MAGE' | 'CATAPULT' | 'BALLISTA' | 'WALL'
    x: number
    y: number
    // Renvoyés par le backend (TowerResponse) — pilotent le rendu visuel des
    // effets de combat (voir drawEffects) sans dupliquer côté frontend la
    // logique de profil de dégâts définie dans TowerType côté Java.
    damageType?: 'SINGLE_TARGET' | 'AOE' | 'CONTINUOUS'
    splashRadius?: number
    // PV courants/max de la structure — absents tant que le backend n'a pas
    // été redéployé avec le champ (voir GameMapMapper) ; dans ce cas on ne
    // dessine simplement pas de barre de vie pour la tour.
    hp?: number
    maxHp?: number
    // Niveau d'amélioration (coût/dégâts croissants, voir UpgradeTowerService) et
    // priorité de tir choisie par le joueur (voir TargetingMode) — renvoyés par le
    // backend (TowerResponse) et utilisés par la carte de tour (voir game/page).
    level?: number
    targetingMode?: 'CLOSEST' | 'FIRST' | 'STRONGEST'
}

// Verdict de pose pour l'aperçu de construction : la scène applique les règles
// de terrain (terrainVerdict : case libre, couloir, bande constructible, limite
// de murs), puis, si elles passent, le validateur de la page (or disponible…).
export interface PlacementVerdict {
    ok: boolean
    reason?: string // raison courte d'un refus, affichée au-dessus de la case
    cost?: number   // coût affiché quand la pose est possible
}

export interface EnemySnapshot {
    id: string
    type: string
    x: number
    y: number
    hp: number
    maxHp: number
}

export interface DamageEvent {
    towerId: string
    enemyId: string
    damage: number
}

// Dégât infligé par un Sapeur à la tour qu'il assiège (voir
// WaveSimulationService.TowerDamageEvent côté backend) — distinct de
// DamageEvent (tour → ennemi) puisque le sens de l'attaque est inversé ici.
export interface TowerDamageEvent {
    trace?: Siege
    enemyId: string
    towerId: string
    damage: number
}

// Pulsation d'aura/AoE d'un Boss (voir WaveSimulationService.BossAbilityEvent
// côté backend) : un évènement par Boss à chaque déclenchement, même quand
// alliesHealed/towersHit valent 0 — sert à animer le pulse à l'écran.
export interface BossAbilityEvent {
    aura?: Siege | null
    bossId: string
    x: number
    y: number
    alliesHealed: number
    towersHit: number
}

export interface TickSnapshot {
    terrain?: TerrainSnapshot
    tick: number
    // Tours étourdies par le pulse d'un Boss pendant ce tick (état complet par
    // tick, recalculé côté backend) : grisées tant qu'elles y figurent — le
    // frontend ne compte aucune durée lui-même.
    stunnedTowers: string[]
    enemies: EnemySnapshot[]
    damageEvents: DamageEvent[]
    towerDamageEvents: TowerDamageEvent[]
    deaths: string[]
    reachedCastle: string[]
    destroyedTowers: string[]
    bossAbilityEvents: BossAbilityEvent[]
    // Ennemis touchés par la défense du château ce tick (tir des remparts).
    castleAttacks?: string[]
    castleHp: number
}

// Couleurs par type de tour
const TOWER_COLORS: Record<string, number> = {
    ARCHER: 0x22c55e,   // vert
    MAGE: 0x8b5cf6,     // violet
    CATAPULT: 0xf97316, // orange
    BALLISTA: 0x94a3b8, // gris-bleu
    WALL: 0x78716c,     // pierre — structure passive, volontairement terne
}

// Mur : barricade centrée et orientée sur le couloir (pas une tour) — inchangé.
const WALL_WIDTH = 1.3

// Profondeurs d'affichage (setDepth). Sol, décor et calques Graphics « au sol »
// restent ≤ 0 ; les UNITÉS (tours, armes, ennemis) sont triées par la position
// de leurs pieds — plus bas à l'écran = devant — dans une plage étroite au-dessus ;
// les repères d'interface passent par-dessus (pastilles 6, projectiles 9, impacts 10).
const DEPTH_RANGE = 0.5  // cercle de portée (tour survolée/sélectionnée), sous les unités
const DEPTH_UNITS = 1    // + pieds (en cases) / 100 → 1.00 … 1.17
const DEPTH_FOCUS = 4.5  // cadre de survol / coins de sélection, au-dessus des unités
const DEPTH_BARS = 5     // barres de vie (tours + ennemis), toujours lisibles
const DEPTH_LABEL = 7     // étiquette de l'aperçu de pose (coût / raison du refus)
const DEPTH_WATER = 0.35 // eau de crue (printemps), sous les tours qui y ont les pieds
const DEPTH_FOG = 0.4    // entre le terrain et les portées
const DEPTH_RAIN = 58    // pluie (printemps), sous la neige (60)
const DEPTH_PUDDLES = -1.5 // flaques de pluie : sur le sol et la route, sous les parcelles (-1)
const RAIN_ANGLE = 12    // inclinaison des gouttes (vent), en degrés
const unitDepth = (footCellY: number) => DEPTH_UNITS + footCellY / 100

// Mirage (biome désert) : longueur d'onde de la texture tuilée (~2π/0.035, la
// fréquence d'origine) et amplitude dessinée dans la texture.
const HEAT_WAVELENGTH = 180
const HEAT_TEX_AMP = 3

// Police de lecture pour les textes du canvas (étiquettes) : simple et nette,
// la pixel/médiévale reste réservée à l'habillage.
const READABLE_FONT = 'system-ui, -apple-system, "Segoe UI", Roboto, sans-serif'

// Survol / sélection d'une tour posée (voir refreshFocus). La tour est éclaircie
// (teinte en mode SCREEN), jamais agrandie : grossir recréerait le chevauchement.
const HOVER_COLOR = 0xf5ecd0  // crème : survol
const SELECT_COLOR = 0xf2c94c // or : sélection (même or que les pastilles de palier)
const HOVER_TINT = 0x3a3a3a   // éclaircie neutre
const SELECT_TINT = 0x4a3c12  // éclaircie chaude, dorée

// Couleurs par type d'ennemi
const ENEMY_COLORS: Record<string, number> = {
    GOBLIN: 0x84cc16,      // vert clair
    ORC: 0xb45309,         // marron
    TROLL: 0x6b7280,       // gris
    DARK_KNIGHT: 0x4338ca, // violet sombre
    SAPEUR: 0xdc2626,      // rouge — signale visuellement la menace sur les tours
    CHARIOT: 0x0ea5e9,     // cyan acier — l'engin de siège qui tire en avançant
    BOSS_WARLORD: 0xeab308, // or — distinct de tout le reste, signale le premier boss
}

const ENEMY_SHEETS = Object.entries(actors).flatMap(([type, actor]) =>
    actor.origins.map((_, variant) => ({ type, actor, variant, key: enemyKey(type, variant) }))
)

export class GameScene extends Phaser.Scene {
    private siege!: SiegeFx
    private targets = new Map<string, Siege>()
    private towersGraphics!: Phaser.GameObjects.Graphics
    private enemiesGraphics!: Phaser.GameObjects.Graphics
    // Calque dédié aux effets de combat (rayon continu, cercle de zone, tir
    // mono-cible) — séparé de enemiesGraphics pour pouvoir le vider/redessiner
    // indépendamment à chaque tick sans repasser par drawEnemies.
    private effectsGraphics!: Phaser.GameObjects.Graphics
    // Aperçu de pose : surbrillance verte/rouge de la case survolée + cercle de
    // portée du type à poser. Actif seulement si buildPreviewType est posé (via
    // setBuildPreview, solo comme multi).
    private previewGraphics!: Phaser.GameObjects.Graphics
    private buildPreviewType: string | null = null
    private terrainForecast?: TerrainForecast
    private terrainLayer?: Phaser.GameObjects.Image
    private terrainKey = ''
    private seasonalCombat = false
    // Brume (automne) : cases de la vague affichée (portées), nappe et sa signature.
    private currentFog = new Set<string>()
    private fogImages: Phaser.GameObjects.Image[] = []
    private fogSignature = ''
    private fogSerial = 0
    // Boue (automne) : flaques de la vague affichée ; une averse accompagne chaque déplacement.
    private mudImage?: Phaser.GameObjects.Image
    private mudSignature = ''
    private mudSerial = 0
    private rainShowerTimer?: Phaser.Time.TimerEvent
    // Crue (printemps) : eau sur les berges, gouttes de pluie et voile d'averse.
    private floodLayers: { water: Phaser.GameObjects.Image; glints: Phaser.GameObjects.Image; glintX: number; axis: 'x' | 'y' }[] = []
    private floodSignature = ''
    private bankAlertLayer?: Phaser.GameObjects.Image
    private rippleCells: Cell[] = []
    // Grêle (printemps) : grêlons réutilisés, rebonds au sol, voile froid.
    private hailStones: { img: Phaser.GameObjects.Image; x: number; y: number; v: number; land: number }[] = []
    private hailVisible = 0
    private hailLevel: 'none' | 'light' | 'storm' = 'none'
    private hailShade?: Phaser.GameObjects.Image
    private hailBounces: Phaser.GameObjects.Image[] = []
    private hailBounceNext = 0
    private floodWakes = new Map<string, Phaser.GameObjects.Image>()
    private rainDrops: { img: Phaser.GameObjects.Image; x: number; y: number; v: number }[] = []
    private rainLevel: 'none' | 'drizzle' | 'storm' = 'none'
    private rainVisible = 0
    private rainShade?: Phaser.GameObjects.Image
    private rippleTimer?: Phaser.Time.TimerEvent
    private ripples: Phaser.GameObjects.Image[] = []
    private puddles?: Phaser.GameObjects.Image
    private puddleSpots: { x: number; y: number; rw: number; rh: number }[] = []
    private puddleRippleTimer?: Phaser.Time.TimerEvent
    private puddleRipples: Phaser.GameObjects.Image[] = []
    private hoverCell: { x: number; y: number } | null = null
    // Repères de la tour survolée / sélectionnée (voir refreshFocus) : cercle de
    // portée SOUS les unités, cadre et coins dorés AU-DESSUS.
    private rangeGraphics!: Phaser.GameObjects.Graphics
    private focusGraphics!: Phaser.GameObjects.Graphics
    // Barres de vie des ennemis : calque à part, au-dessus des unités, pour qu'un
    // ennemi qui passe derrière une tour garde sa jauge visible.
    private enemyBarsGraphics!: Phaser.GameObjects.Graphics
    // Inspection des tours posées au survol (voir setTowerInspect) et tour
    // sélectionnée par la page (voir setSelectedTower).
    private inspectEnabled = false
    private hoveredTowerId: string | null = null
    private selectedTowerId: string | null = null
    // Aperçu de pose : validateur fourni par la page (or, limite de murs…),
    // silhouette translucide de la tour à poser et étiquette coût / refus.
    private placementValidator?: (type: string, x: number, y: number) => PlacementVerdict
    private ghost: {
        type: string
        base: Phaser.GameObjects.Image | Phaser.GameObjects.Sprite
        weapon?: Phaser.GameObjects.Sprite
    } | null = null
    private ghostLabel?: Phaser.GameObjects.Text
    // Prévenu quand les PV / la présence des tours changent PENDANT une vague solo
    // (siège, destruction) : la carte de tour de la page reste juste en combat.
    private onTowersLive?: (towers: TowerData[]) => void
    // Solo : deux derniers ticks rendus, interpolés image par image dans update()
    // (comme la coop) → déplacements continus au lieu de sauts toutes les 120 ms.
    private soloPrev: { enemies: EnemySnapshot[]; t: number } | null = null
    private soloCurr: {
        enemies: EnemySnapshot[]; t: number
        deaths: string[]; reached: Set<string>
    } | null = null
    // Positions définitives du tick courant déjà dessinées : inutile de redessiner
    // jusqu'au tick suivant.
    private soloSettled = false

    // Map active (tracé + biome). Fixée par le canvas AVANT le boot de la scène
    // (setActiveMap) ; create() rend alors le bon terrain/décor. Défaut = désert.
    // Première carte du catalogue jusqu'à setActiveMap (le catalogue est chargé avant la scène).
    private activeMapId = getMaps()[0]?.id ?? ''
    setActiveMap(id: string) { this.activeMapId = id }
    private get mapDef() { return getMapDef(this.activeMapId) }
    private get pathEnd(): Cell { return this.mapDef.waypoints[this.mapDef.waypoints.length - 1] }
    private onCellClick?: (x: number, y: number) => void
    // Effet d'ambiance neige (biome snow) : flocons mis à jour chaque frame.
    // Particules d'ambiance (neige / sable soufflé) : une petite Image par grain,
    // déplacée chaque frame — regroupées par le moteur en un seul lot de quads,
    // bien moins cher que des cercles redessinés dans un Graphics (voir bakeStatic).
    private snowflakes: { img: Phaser.GameObjects.Image; x: number; y: number; vy: number; vx: number }[] = []
    // Mirage / ondes de chaleur (biome desert) : lignes ondulantes animées.
    // Lignes du mirage : une bande d'onde tuilée par ligne, défilée et pulsée.
    private heatLines: Phaser.GameObjects.TileSprite[] = []
    // Les coordonnées de jeu et la caméra ne bougent jamais.
    private animatedScenery: { image: Phaser.GameObjects.Image; phase: number }[] = []
    private stronghold?: Phaser.GameObjects.Image
    private wear = 0
    private lastCastleHp?: number
    private hitUntil = 0

    setCastleHealth(hp: number, maximum: number) {
        if (maximum <= 0) return
        if (this.stronghold && this.lastCastleHp !== undefined && hp < this.lastCastleHp) {
            this.hitUntil = this.time.now + 120
        }
        this.lastCastleHp = hp
        this.wear = damageStage(hp, maximum)
    }
    private layers: { image: Phaser.GameObjects.Image; x: number; y: number; drift: number }[] = []
    private wind = { x: 0, y: 0, tx: 0, ty: 0 }
    private heatPhase = 0
    private waveTimer?: Phaser.Time.TimerEvent
    // Fonction de rendu du tick courant, conservée pour reprendre après une pause
    // de tuto (voir playWave / resumeWave).
    private waveRender?: () => void
    // Compteur de performance (outil de dev, activé par ?perf=1 dans l'URL) :
    // fps, temps CPU d'une image (update + rendu), ennemis et objets affichés.
    private perfEnabled = false
    private perfFrames: number[] = []
    // Évite de rejouer la volée d'explosions du château plusieurs fois (une seule
    // chute par vague).
    private castleFell = false
    // Indexées par id pour retrouver rapidement la tour à l'origine d'un
    // DamageEvent pendant playWave (position + profil de dégâts). Contient des
    // COPIES des données React (voir drawTowers) : les PV y sont décrémentés en
    // direct pendant l'animation (voir renderTick) sans toucher au store.
    private towersById = new Map<string, TowerData>()
    // Pastilles de palier (✦) par tour : Text RÉUTILISÉS d'un redraw à l'autre
    // (seuls le texte et la position sont mis à jour). Les recréer à chaque
    // drawTowers coûtait une texture par tour améliorée — 15 fois par seconde en
    // coop. Celles d'une tour disparue ou redescendue sous le niveau 2 sont
    // détruites en fin de drawTowers (sinon pastille fantôme).
    private towerPips = new Map<string, Phaser.GameObjects.Text>()
    private pipsDrawn = new Set<string>()
    // Tours reçues AVANT que la scène soit prête (create() est asynchrone) :
    // rejouées à la fin de create(). Cas typique : reprise de partie persistée
    // (gameId en localStorage) où la réponse du serveur peut arriver avant
    // l'initialisation de Phaser — sans ce tampon, le premier drawTowers était
    // silencieusement perdu et les tours n'apparaissaient jamais à l'écran.
    private pendingTowers: TowerData[] | null = null
    // Sprites d'ennemis animés, indexés par id d'ennemi — réutilisés
    // d'un tick à l'autre, détruits quand l'ennemi disparaît (mort/fuite) ou en
    // fin de vague. Seuls les types du bestiaire ont un atlas
    // chargé ; les autres retombent sur les formes géométriques (drawEnemies).
    private enemySprites = new Map<string, Phaser.GameObjects.Sprite>()
    // Images statiques des tours (bâtiments), indexées par id — réutilisées et
    // réconciliées à chaque drawTowers (créées à la pose, retirées à la
    // destruction). Chaque bâtiment conserve sa phase pendant les resynchronisations.
    private towerSprites = new Map<string, Phaser.GameObjects.Image | Phaser.GameObjects.Sprite>()
    // Sprite d'arme rotative superposé (Archer, Baliste) — clé = id de la tour.
    private towerWeapons = new Map<string, Phaser.GameObjects.Sprite>()
    private battle!: BattleFx
    private poses = new Map<string, { row: number; level: number; phase: number; fired: number; duration: number }>()
    private previewUpgrade = false
    private reducedMotion = window.matchMedia('(prefers-reduced-motion: reduce)')
    private lastPose = -Infinity
    private magicFxTick = new Map<string, number>()

    // ── Multijoueur coop ──────────────────────────────────────────────────
    // La même scène sert au rendu du flux de snapshots serveur (~8 Hz) : au lieu
    // de rejouer une vague pré-calculée (playWave), on reçoit l'état autoritaire
    // et on l'interpole image par image (update). coopActive bascule ce mode.
    private coopActive = false
    private coopPrev: { enemies: EnemySnapshot[]; t: number } | null = null
    private coopCurr: { enemies: EnemySnapshot[]; t: number } | null = null
    // Ennemis disparus entre deux snapshots, classés pour rejouer la bonne anim
    // (le snapshot ne dit pas POURQUOI un ennemi part) : mort (tué par une tour)
    // ou arrivée au château (proche de PATH_END).
    private coopDeaths: string[] = []
    private coopReached = new Set<string>()
    private onCoopReady?: () => void
    // Cadence de la boucle live serveur (voir MatchTicker TICK_MS = 120 ms,
    // aligné sur un tick solo pour un combat fidèle).
    private static readonly COOP_TICK_MS = 120

    constructor() {
        super({ key: 'GameScene' })
    }

    preload() {
        this.load.spritesheet('duchy-' + this.activeMapId, duchyTexture(this.activeMapId), {
            frameWidth: FORT_WIDTH, frameHeight: FORT_HEIGHT,
        })
        for (const {type, actor, variant, key} of ENEMY_SHEETS) {
            this.load.spritesheet(`enemy-${key}`, enemyTexture(type, variant), {
                frameWidth: actor.size, frameHeight: actor.size,
            })
        }
        this.load.image('tower-WALL', '/fortifications/wall.png')
        this.load.spritesheet('fortifications', towerTexture(this.mapDef.biome), {
            frameWidth: width, frameHeight: height,
        })
    }

    create() {
        this.drawTerrain()
        this.initWeather()

        this.previewGraphics = this.add.graphics() // sous les tours/ennemis (aperçu de pose)
        this.towersGraphics = this.add.graphics()
        this.enemiesGraphics = this.add.graphics()
        this.effectsGraphics = this.add.graphics()
        // towersGraphics ne porte plus que les barres de vie (et le repli
        // géométrique) : au-dessus des sprites, sinon la tour les masquerait.
        this.towersGraphics.setDepth(DEPTH_BARS)
        this.enemyBarsGraphics = this.add.graphics().setDepth(DEPTH_BARS)
        this.rangeGraphics = this.add.graphics().setDepth(DEPTH_RANGE)
        this.focusGraphics = this.add.graphics().setDepth(DEPTH_FOCUS)

        for (const {type, actor, key} of ENEMY_SHEETS) {
            const register = (action: string, start: number, end: number, frameRate: number, repeat: number) => {
                if (this.anims.exists(key + action)) return
                this.anims.create({
                    key: key + action,
                    frames: this.anims.generateFrameNumbers(`enemy-${key}`, {start, end}),
                    frameRate, repeat,
                })
            }
            register('-walk', 0, actor.walk - 1, actor.walkFps, -1)
            register('-die', actor.walk, firstAttack(type) - 1, 14, 0)
            register('-attack', firstAttack(type), enemyFrames(type) - 1, actor.attackFps, actor.origins.length > 1 ? 0 : -1)
        }

        this.battle = new BattleFx(this)
        if (this.activeMapId === 'desert') prepareDragon(this.textures)
        this.siege = new SiegeFx(this, CELL_SIZE, bossVariant(this.activeMapId))
        this.drawGrid()
        this.drawPath()
        this.renderTerrainState()
        this.prewarmShaders()

        // Rejoue les tours arrivées pendant l'initialisation de la scène
        // (reprise de partie : la réponse du serveur peut précéder ce create()).
        if (this.pendingTowers) {
            const pending = this.pendingTowers
            this.pendingTowers = null
            this.drawTowers(pending)
        }

        this.bindGridCursor()
        // Écoute les clics sur le canvas
        this.input.on('pointerdown', (pointer: Phaser.Input.Pointer) => {
            const cellX = Math.floor(pointer.x / CELL_SIZE)
            const cellY = Math.floor(pointer.y / CELL_SIZE)

            // Vérifie seulement que le clic est dans la grille : la règle du
            // couloir (interdit aux tours, obligatoire pour le mur) dépend du
            // type sélectionné, que seule la page connaît — voir handleCellClick.
            if (
                cellX >= 0 && cellX < GRID_WIDTH &&
                cellY >= 0 && cellY < GRID_HEIGHT
            ) {
                this.onCellClick?.(cellX, cellY)
            }
        })

        // Survol : suit la case sous le curseur → inspection des tours posées
        // (refreshFocus) et aperçu de pose. Ne redessine qu'au changement de case.
        this.input.on('pointermove', (pointer: Phaser.Input.Pointer) => {
            if (!pointer.wasTouch) {
                this.wind.tx = 2 * pointer.x / (GRID_WIDTH * CELL_SIZE) - 1
                this.wind.ty = 2 * pointer.y / (GRID_HEIGHT * CELL_SIZE) - 1
            }
            const x = Math.floor(pointer.x / CELL_SIZE)
            const y = Math.floor(pointer.y / CELL_SIZE)
            this.hoverAt({x,y})
        })
        // Curseur sorti du canvas. 'gameout' et non 'pointerout' : ce dernier ne
        // concerne que les GameObjects interactifs (il n'y en a aucun ici), si bien
        // que l'aperçu restait affiché après avoir quitté le plateau.
        this.input.on(Phaser.Input.Events.GAME_OUT, () => {
            this.wind.tx = this.wind.ty = 0
            this.hoverAt(null)
        })

        if (this.perfEnabled) this.setupPerfOverlay()

        // Coop : signale que la scène est prête (textures chargées, calques créés)
        // pour que le canvas commence à pousser les snapshots serveur.
        this.onCoopReady?.()
    }

    /**
     * Préchauffage des shaders. Phaser 4 compile un programme WebGL par NOMBRE de
     * textures distinctes dans un lot de rendu (de 1 à maxTextures), à la première
     * rencontre. En pleine partie, chaque nouveau compte (nouvel ennemi, texte,
     * effet…) déclenchait une compilation bloquante : jusqu'à ~150 ms par
     * programme au banc de charge, 400+ ms cumulés au démarrage d'une vague. On
     * les compile tous ici : pendant quelques images, des lots de 1 à N textures
     * minuscules, cachés sous le terrain (depth -30) et séparés par un Graphics
     * (qui coupe le lot et compile au passage le shader des formes pleines).
     */
    private prewarmShaders() {
        if (!(this.renderer instanceof Phaser.Renderer.WebGL.WebGLRenderer)) return
        const keys = this.textures.getTextureKeys().filter((k) => !k.startsWith('__'))
        const max = Math.min(this.renderer.maxTextures, keys.length)
        const warm: Phaser.GameObjects.GameObject[] = []
        for (let count = 1; count <= max; count++) {
            for (let i = 0; i < count; i++) {
                warm.push(this.add.image(2, 2, keys[i]).setScale(0.01).setAlpha(0.01).setDepth(-30))
            }
            warm.push(this.add.graphics().setDepth(-30).fillStyle(0xffffff, 0.01).fillRect(0, 0, 1, 1))
        }
        // Quelques images : laisse aussi finir les compilations en parallèle
        // (KHR_parallel_shader_compile), là où le navigateur les propose.
        this.time.delayedCall(400, () => warm.forEach((o) => o.destroy()))
    }

    /** Active le compteur de performance (à appeler avant le boot de la scène). */
    enablePerfOverlay() {
        this.perfEnabled = true
    }

    /**
     * Compteur affiché en haut à gauche, rafraîchi toutes les 500 ms. Le temps CPU
     * est mesuré du début de l'étape (PRE_STEP) à la fin du rendu (POST_RENDER) :
     * c'est le budget à tenir sous ~16 ms pour du 60 fps.
     */
    private setupPerfOverlay() {
        const text = this.add.text(4, 4, '', {
            fontFamily: 'monospace', fontSize: '11px', color: '#9ef59e',
            backgroundColor: 'rgba(0,0,0,0.65)', padding: { x: 4, y: 2 }, resolution: 2,
        }).setDepth(100)
        let stepStart = 0
        this.game.events.on(Phaser.Core.Events.PRE_STEP, () => { stepStart = performance.now() })
        this.game.events.on(Phaser.Core.Events.POST_RENDER, () => { this.perfFrames.push(performance.now() - stepStart) })
        this.time.addEvent({
            delay: 500, loop: true, callback: () => {
                const frames = this.perfFrames
                this.perfFrames = []
                if (frames.length === 0) return
                const avg = frames.reduce((a, b) => a + b, 0) / frames.length
                text.setText(
                    `${Math.round(this.game.loop.actualFps)} fps · CPU ${avg.toFixed(1)} ms (max ${Math.max(...frames).toFixed(1)})`
                    + ` · ${this.enemySprites.size} ennemis · ${this.children.list.length} objets`,
                )
            },
        })
    }

    update(_time: number, delta: number) {
        // Effet d'ambiance (neige qui tombe) — avant tout return, sinon coupé en solo.
        this.battle.update(delta)
        this.updateActors()
        // Les effets utilisent les positions et les poses de cette même image.
        this.siege.update(delta, this.enemySprites, this.reducedMotion.matches)
        this.animateDefenses(this.time.now)
        this.updateWeather(delta)
        this.updateRain(delta)
        this.updateHail(delta)
    }

    private updateActors() {
        // Solo : playWave() fournit un tick toutes les TICK_DELAY_MS ; on interpole
        // les ennemis entre les deux derniers pour un mouvement continu à 60 fps.
        // Purement visuel : le combat est déjà résolu côté serveur. Contrepartie :
        // l'affichage a jusqu'à un tick de retard sur la simulation.
        if (this.soloCurr) {
            if (this.soloSettled && !this.targets.size && !this.siege.active) return
            const curr = this.soloCurr
            const { enemies, alpha } = this.interpolateEnemies(this.soloPrev, curr, TICK_DELAY_MS)
            this.drawEnemies(enemies, curr.deaths, curr.reached)
            if (alpha >= 1) this.soloSettled = true
            return
        }

        // Coop : même interpolation entre les deux derniers snapshots serveur.
        if (!this.coopActive || !this.coopCurr) return
        const { enemies } = this.interpolateEnemies(this.coopPrev, this.coopCurr, GameScene.COOP_TICK_MS)
        this.drawEnemies(enemies, this.coopDeaths, this.coopReached)
    }

    /**
     * Positions des ennemis entre deux états reçus (alpha 0 → prev, 1 → curr).
     * Un ennemi absent de prev (il vient d'apparaître) est pris à sa position courante.
     */
    private interpolateEnemies(
        prev: { enemies: EnemySnapshot[]; t: number } | null,
        curr: { enemies: EnemySnapshot[]; t: number },
        periodMs: number,
    ): { enemies: EnemySnapshot[]; alpha: number } {
        if (!prev) return { enemies: curr.enemies, alpha: 1 }
        const alpha = Math.min(1, (performance.now() - curr.t) / periodMs)
        if (alpha >= 1) return { enemies: curr.enemies, alpha }
        const prevById = new Map(prev.enemies.map((e) => [e.id, e]))
        const enemies = curr.enemies.map((e) => {
            const p = prevById.get(e.id)
            return p ? { ...e, x: p.x + (e.x - p.x) * alpha, y: p.y + (e.y - p.y) * alpha } : e
        })
        return { enemies, alpha }
    }

    shutdown() {
        this.waveTimer?.remove()
        this.clearEnemySprites()
        for (const sprite of this.towerSprites.values()) sprite.destroy()
        this.towerSprites.clear()
        for (const weapon of this.towerWeapons.values()) weapon.destroy()
        this.towerWeapons.clear()
        this.poses.clear()
        this.animatedScenery = []
        this.stronghold = undefined
        this.layers = []
        for (const pips of this.towerPips.values()) pips.destroy()
        this.towerPips.clear()
    }

    // ── API publique appelée depuis React ────────────────────────────────

    private hoverAt(cell: Cell | null) {
        if (this.hoverCell?.x === cell?.x && this.hoverCell?.y === cell?.y) return
        this.hoverCell = cell
        if (this.syncHoveredTower()) this.refreshFocus()
        if (this.buildPreviewType) this.drawBuildPreview()
    }

    private bindGridCursor() {
        const canvas = this.game.canvas
        const marker = this.add.graphics().setDepth(65)
        let cell: Cell = { x: 9, y: 5 }
        let visible = false
        canvas.tabIndex = 0
        canvas.setAttribute('aria-label', 'Plateau. Flèches pour viser, Entrée pour agir.')
        const hide = () => {
            if (!visible) return
            visible = false
            marker.clear()
            this.hoverAt(null)
        }
        boards.set(canvas, action => {
            if (action === 'hide') { hide(); return }
            if (!this.scene.isActive()) return
            if (action in directions) cell = stepCell(cell, action as Direction, GRID_WIDTH, GRID_HEIGHT)
            // Le premier appui sans curseur sert à viser, jamais à acheter.
            if (action === 'confirm' && visible) {
                this.onCellClick?.(cell.x, cell.y)
                return
            }
            visible = true
            this.hoverAt(cell)
            const x = cell.x * CELL_SIZE, y = cell.y * CELL_SIZE
            canvas.setAttribute('aria-label', 'Plateau · colonne ' + (cell.x+1) + ', ligne ' + cell.y)
            marker.clear()
            for (const i of [0,1]) for (const j of [0,1]) {
                const u = x+i*(CELL_SIZE-4), v = y+j*(CELL_SIZE-4)
                marker.fillStyle(0x160f22).fillRect(u-1-8*i,v-1,14,6).fillRect(u-1,v-1-8*j,6,14)
                marker.fillStyle(0xffdf75).fillRect(u-8*i,v,12,4).fillRect(u,v-8*j,4,12)
                marker.fillStyle(0xfffce1).fillRect(u,v,4,4)
            }
        })
        canvas.addEventListener('pointermove', hide, true)
        canvas.addEventListener('pointerdown', hide)
        canvas.addEventListener('blur', hide)
        this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => {
            boards.delete(canvas)
            canvas.removeEventListener('pointermove', hide, true)
            canvas.removeEventListener('pointerdown', hide)
            canvas.removeEventListener('blur', hide)
        })
    }

    setOnCellClick(callback: (x: number, y: number) => void) {
        this.onCellClick = callback
    }

    /**
     * Aperçu de pose : type de tour sélectionné → cercle de portée + case
     * verte/rouge au survol. null = désactive (combat, fin de partie).
     */
    setBuildPreview(type: string | null) {
        this.buildPreviewType = type
        if (!this.previewGraphics) return
        if (!type) { this.previewGraphics.clear(); this.hideGhost(); return }
        this.drawBuildPreview()
    }

    /**
     * Validateur de pose fourni par la page, appliqué après les règles de terrain
     * (voir terrainVerdict) : or disponible, et coût affiché quand la pose passe.
     */
    setPlacementValidator(fn?: (type: string, x: number, y: number) => PlacementVerdict) {
        this.placementValidator = fn
        if (this.buildPreviewType) this.drawBuildPreview()
    }

    /** Abonnement aux PV / destructions de tours pendant une vague solo (voir onTowersLive). */
    setOnTowersLive(callback?: (towers: TowerData[]) => void) {
        this.onTowersLive = callback
    }

    /**
     * Inspection des tours posées au survol : éclaircie + cadre de la case +
     * portée réelle (voir refreshFocus). Activée quand un clic sur une tour la
     * sélectionne vraiment (solo, y compris pendant une vague en lecture seule ;
     * coop et versus) ; coupée sinon pour ne pas suggérer une interaction qui
     * n'existe pas (fin de partie).
     */
    setTowerInspect(enabled: boolean) {
        this.inspectEnabled = enabled
        this.syncHoveredTower()
        this.refreshFocus()
        if (this.buildPreviewType) this.drawBuildPreview()
    }

    /**
     * Tour posée sélectionnée (id, null = aucune) — la même que la carte de tour
     * du panneau : coins dorés sur sa case, éclaircie dorée et portée réelle
     * (niveau compris) tant qu'elle reste sélectionnée.
     */
    setSelectedTower(id: string | null, preview = false) {
        this.previewUpgrade = preview
        this.selectedTowerId = id
        this.refreshFocus()
    }

    /**
     * Aperçu de pose sur la case survolée : case verte/rouge, silhouette
     * translucide de la tour à sa taille finale, cercle de portée, et une
     * étiquette — le coût si la pose est possible, sinon la raison du refus.
     */
    private drawBuildPreview() {
        if (!this.previewGraphics) return
        this.previewGraphics.clear()
        const type = this.buildPreviewType
        const cell = this.hoverCell
        const inGrid = !!cell && cell.x >= 0 && cell.x < GRID_WIDTH && cell.y >= 0 && cell.y < GRID_HEIGHT
        // Survol d'une tour posée (inspection active) : c'est elle qu'on met en
        // avant (refreshFocus) — un clic la sélectionne, il ne pose rien.
        if (!type || !cell || !inGrid || this.hoveredTowerId) { this.hideGhost(); return }

        const terrain = this.terrainVerdict(type, cell.x, cell.y)
        const verdict = terrain.ok && this.placementValidator ? this.placementValidator(type, cell.x, cell.y) : terrain
        const ok = verdict.ok

        const px = cell.x * CELL_SIZE, py = cell.y * CELL_SIZE
        const color = ok ? 0x5bbd3a : 0xd64545
        this.previewGraphics.fillStyle(color, 0.3)
        this.previewGraphics.fillRect(px, py, CELL_SIZE, CELL_SIZE)
        this.previewGraphics.lineStyle(2, color, 0.9)
        this.previewGraphics.strokeRect(px + 1, py + 1, CELL_SIZE - 2, CELL_SIZE - 2)

        // Cercle de portée (tours à tir uniquement), atténué si la pose est refusée ;
        // réduit si la case sera dans la brume à la prochaine vague.
        const baseRange = towerRangeAt(type)
        const range = baseRange > 0 ? baseRange - this.fogPenaltyAt(cell.x, cell.y) : 0
        if (range > 0) {
            const cx = px + CELL_SIZE / 2, cy = py + CELL_SIZE / 2
            this.previewGraphics.fillStyle(0xffe066, ok ? 0.06 : 0.03)
            this.previewGraphics.fillCircle(cx, cy, range * CELL_SIZE)
            this.previewGraphics.lineStyle(2, 0xffe066, ok ? 0.6 : 0.3)
            this.previewGraphics.strokeCircle(cx, cy, range * CELL_SIZE)
        }

        // Silhouette : la vraie tour, translucide, à sa taille et sa place finales
        // (rougie si refusée) → on juge l'encombrement avant de payer.
        const ghost = this.ensureGhost(type)
        const topY = this.placeTowerParts(type, cell.x, cell.y, ghost.base, ghost.weapon)
        for (const part of [ghost.base, ghost.weapon]) {
            if (!part) continue
            part.setVisible(true).setAlpha(ok ? 0.6 : 0.4)
            if (ok) part.clearTint()
            else part.setTintMode(Phaser.TintModes.MULTIPLY).setTint(0xff7070)
        }

        // Étiquette : coût si la pose est possible, sinon la raison du refus.
        const text = ok
            ? (verdict.cost != null ? `${verdict.cost} or` : '')
                + (this.mapDef.bankCells.some(p => p.x === cell.x && p.y === cell.y) ? ` · berge inondable (crues v. ${floodWavesLabel()})` : '')
                + (baseRange > 0 && this.fogPenaltyAt(cell.x, cell.y) > 0 ? ' · brume : −1 portée' : '')
            : (verdict.reason ?? 'Pose impossible')
        const label = this.ensureGhostLabel()
        label.setVisible(text !== '')
        if (!text) return
        label.setText(text).setColor(ok ? '#f2c94c' : '#ffb4a8')
        const half = label.width / 2
        label.setPosition(
            Phaser.Math.Clamp(px + CELL_SIZE / 2, half + 2, GRID_WIDTH * CELL_SIZE - half - 2),
            Math.max(label.height + 1, topY - 2),
        )
    }

    /** Règles de terrain, valables en solo comme en multi (le serveur reste l'arbitre). */
    private terrainVerdict(type: string, x: number, y: number): PlacementVerdict {
        if (this.getTowerAt(x, y)) return { ok: false, reason: 'Case occupée' }
        if (y < TOP_RESERVED_ROWS) return { ok: false, reason: 'Rangée réservée' }
        const corridor = mapIsCorridor(this.mapDef, x, y)
        // Règle de pose et plafond du catalogue serveur : le Mur sur le couloir
        // (dans la limite de maxCount), les tours sur la bande constructible.
        const spec = getTowerSpec(type)
        if (spec?.placement === 'ON_CORRIDOR') {
            if (!corridor) return { ok: false, reason: 'Mur : sur le couloir' }
            const count = [...this.towersById.values()].filter((t) => t.type === type).length
            return spec.maxCount > 0 && count >= spec.maxCount
                ? { ok: false, reason: `Limite de ${spec.maxCount} murs` } : { ok: true }
        }
        if (corridor) return { ok: false, reason: 'Pas sur le couloir' }
        return mapIsBuildable(this.mapDef, x, y) ? { ok: true } : { ok: false, reason: 'Impossible' }
    }

    /** Silhouette de l'aperçu (recréée seulement quand le type à poser change). */
    private ensureGhost(type: string) {
        let ghost = this.ghost
        if (!ghost || ghost.type !== type) {
            ghost?.base.destroy()
            ghost?.weapon?.destroy()
            ghost = { type, ...this.createTowerParts(type) }
            this.ghost = ghost
        }
        return ghost
    }

    private ensureGhostLabel() {
        if (!this.ghostLabel) {
            this.ghostLabel = this.add.text(0, 0, '', {
                fontFamily: READABLE_FONT, fontSize: '12px', fontStyle: 'bold', color: '#f2c94c',
                resolution: 2, // net malgré la mise à l'échelle du canvas
            }).setOrigin(0.5, 1).setDepth(DEPTH_LABEL)
            this.ghostLabel.setStroke('#1a1006', 4)
        }
        return this.ghostLabel
    }

    private hideGhost() {
        this.ghost?.base.setVisible(false)
        this.ghost?.weapon?.setVisible(false)
        this.ghostLabel?.setVisible(false)
    }

    // ── Survol / sélection des tours posées ──────────────────────────────

    /** Tour (ou mur) posée sur une case, d'après le dernier état affiché. */
    getTowerAt(x: number, y: number): TowerData | undefined {
        for (const t of this.towersById.values()) if (t.x === x && t.y === y) return t
        return undefined
    }

    /**
     * Recalcule la tour sous le curseur (inspection active ; murs exclus, un clic
     * dessus ne sélectionne rien) et le curseur « main ». Renvoie true si elle a
     * changé — l'appelant redessine alors les repères (refreshFocus).
     */
    private syncHoveredTower(): boolean {
        const cell = this.hoverCell
        const tower = this.inspectEnabled && cell ? this.getTowerAt(cell.x, cell.y) : undefined
        const id = tower && tower.type !== 'WALL' ? tower.id : null
        if (id === this.hoveredTowerId) return false
        this.hoveredTowerId = id
        this.input?.setDefaultCursor(id ? 'pointer' : '')
        return true
    }

    /**
     * Repères de la tour survolée et de la tour sélectionnée. On n'agrandit jamais
     * la tour (ça recréerait le chevauchement) : on l'éclaircit, on marque SA case
     * et on trace SA portée réelle.
     * - survol : cadre crème + portée discrète ;
     * - sélection : coins dorés (repris dans le panneau) + portée dorée.
     * Le cercle ne concerne que ces deux tours → le plateau reste lisible.
     */
    private refreshFocus() {
        if (!this.rangeGraphics) return
        this.applyFocusTints()
        this.rangeGraphics.clear()
        this.focusGraphics.clear()
        if (this.currentFog.size > 0) {
            for (const tower of this.towersById.values()) {
                if (tower.type === 'WALL' || this.fogPenaltyAt(tower.x, tower.y) <= 0) continue
                this.drawFogMark(tower.x * CELL_SIZE + 26, tower.y * CELL_SIZE + 26)
            }
        }

        const selected = this.selectedTowerId ? this.towersById.get(this.selectedTowerId) : undefined
        const hovered = this.hoveredTowerId && this.hoveredTowerId !== this.selectedTowerId
            ? this.towersById.get(this.hoveredTowerId)
            : undefined

        if (hovered) {
            this.drawTowerRange(hovered, HOVER_COLOR, 0.05, 0.5)
            this.focusGraphics.lineStyle(2, HOVER_COLOR, 0.8)
            this.focusGraphics.strokeRect(
                hovered.x * CELL_SIZE + 1, hovered.y * CELL_SIZE + 1, CELL_SIZE - 2, CELL_SIZE - 2,
            )
        }
        if (selected) {
            this.drawTowerRange(selected, SELECT_COLOR, 0.08, 0.8)
            this.drawSelectionCorners(selected.x * CELL_SIZE, selected.y * CELL_SIZE)
        }
    }

    /** Trois filets cyan dans une broche sombre, y compris sur une parcelle blanche. */
    private drawFogMark(x: number, y: number) {
        const g = this.focusGraphics
        g.fillStyle(0x101729)
        g.fillRect(x+2, y, 9, 12)
        g.fillRect(x, y+2, 13, 8)
        g.fillStyle(0x477091).fillRect(x+1, y+2, 11, 8)
        g.fillStyle(0xd0ffff)
        g.fillRect(x+4, y+2, 7, 2)
        g.fillRect(x+2, y+5, 7, 2)
        g.fillRect(x+4, y+8, 7, 2)
    }

    /** Cercle de portée RÉELLE d'une tour (niveau compris, miroir du backend). */
    private drawTowerRange(tower: TowerData, color: number, fillAlpha: number, strokeAlpha: number) {
        const base = towerRangeAt(tower.type, tower.level ?? 1)
        if (base <= 0) return
        const radius = (base - this.fogPenaltyAt(tower.x, tower.y)) * CELL_SIZE // brume : portée réduite
        const cx = tower.x * CELL_SIZE + CELL_SIZE / 2
        const cy = tower.y * CELL_SIZE + CELL_SIZE / 2
        this.rangeGraphics.fillStyle(color, fillAlpha)
        this.rangeGraphics.fillCircle(cx, cy, radius)
        this.rangeGraphics.lineStyle(2, color, strokeAlpha)
        this.rangeGraphics.strokeCircle(cx, cy, radius)
        if (!this.previewUpgrade || tower.id !== this.selectedTowerId) return
        const after = towerRangeAt(tower.type, (tower.level ?? 1) + 1)
        if (after <= base) return
        const expanded = (after - this.fogPenaltyAt(tower.x, tower.y)) * CELL_SIZE
        const dash = 10 / expanded
        const g = this.rangeGraphics
        for (let a = 0; a < Math.PI * 2; a += dash) {
            const x = cx + expanded * Math.cos(a), y = cy + expanded * Math.sin(a)
            const u = cx + expanded * Math.cos(a + dash*.55), v = cy + expanded * Math.sin(a + dash*.55)
            g.lineStyle(3, 0x152536, .65).lineBetween(x, y, u, v)
            g.lineStyle(1.7, 0x7ef8da, 1).lineBetween(x, y, u, v)
        }
    }

    /** Coins dorés aux 4 angles de la case, liserés de sombre (lisibles sur sable comme sur neige). */
    private drawSelectionCorners(px: number, py: number) {
        const g = this.focusGraphics
        const len = 10
        const x0 = px + 1, y0 = py + 1, x1 = px + CELL_SIZE - 1, y1 = py + CELL_SIZE - 1
        const corners: [number, number, number, number][] = [
            [x0, y0, 1, 1], [x1, y0, -1, 1], [x0, y1, 1, -1], [x1, y1, -1, -1],
        ]
        const passes: [number, number][] = [[5, 0x2a1a06], [3, SELECT_COLOR]]
        for (const [width, color] of passes) {
            g.lineStyle(width, color, 1)
            for (const [cx, cy, sx, sy] of corners) {
                g.beginPath()
                g.moveTo(cx + sx * len, cy)
                g.lineTo(cx, cy)
                g.lineTo(cx, cy + sy * len)
                g.strokePath()
            }
        }
    }

    // Teinte appliquée par tour (survol / sélection) : on ne retouche que les
    // sprites concernés — drawTowers tourne à ~8 Hz en coop.
    private focusTints = new Map<string, number>()

    private applyFocusTints() {
        const want = new Map<string, number>()
        if (this.hoveredTowerId) want.set(this.hoveredTowerId, HOVER_TINT)
        if (this.selectedTowerId) want.set(this.selectedTowerId, SELECT_TINT) // la sélection prime
        for (const id of this.focusTints.keys()) if (!want.has(id)) this.tintTower(id, null)
        // Réappliquée à chaque fois : le sprite a pu être recréé entre-temps.
        for (const [id, tint] of want) this.tintTower(id, tint)
        this.focusTints = want
    }

    /** Éclaircit (mode SCREEN : respecte la transparence) ou rétablit une tour, base + arme. */
    private tintTower(id: string, tint: number | null) {
        for (const part of [this.towerSprites.get(id), this.towerWeapons.get(id)]) {
            if (!part) continue
            if (tint == null) part.clearTint()
            else part.setTintMode(Phaser.TintModes.SCREEN).setTint(tint)
        }
    }

    // ── API coop (rendu du flux serveur) ─────────────────────────────────

    setOnCoopReady(callback: () => void) {
        this.onCoopReady = callback
        // La scène est peut-être déjà créée (callback branché tardivement) : dans
        // ce cas on l'appelle tout de suite.
        if (this.enemiesGraphics) callback()
    }

    setTerrainForecast(forecast?: TerrainForecast) {
        this.terrainForecast = forecast
        if (!this.seasonalCombat && !this.coopActive) this.renderTerrainState()
    }

    /**
     * Terrain saisonnier. Le serveur décide des effets ; ces calques représentent
     * seulement son état (snapshot de la vague en cours, sinon l'annonce de la
     * prochaine). Chaque calque est redessiné quand cet état change, jamais à
     * chaque image (voir bakeStatic).
     */
    private renderTerrainState(state?: TerrainSnapshot) {
        if (!this.towersGraphics || !['spring', 'autumn'].includes(this.activeMapId)) return
        const key = JSON.stringify([state, this.terrainForecast, this.seasonalCombat])
        if (key === this.terrainKey) return
        this.terrainKey = key
        const spring = this.activeMapId === 'spring'
        const flooded = state?.flooded ?? false
        const forecastFlood = !this.seasonalCombat && !!this.terrainForecast?.flooded

        // Printemps : berges noyées de cette vague (le sens change à chaque crue), berges
        // annoncées pour la prochaine, grêle en cours ou annoncée.
        const floodCells = state?.flood ?? (flooded ? this.mapDef.bankCells : [])
        const alertCells = forecastFlood ? this.terrainForecast?.affectedCells ?? [] : []
        const hail = !!state?.hail
        const forecastHail = !this.seasonalCombat && !!this.terrainForecast?.hail
        if (spring) {
            const underWater = new Set(floodCells.map((c) => `${c.x},${c.y}`))
            // Berges : terre humide, roseaux et vaguelette (le symbole de la crue).
            const g = this.make.graphics({ x: 0, y: 0 }, false)
            for (const p of this.mapDef.bankCells) {
                const x = p.x * CELL_SIZE, y = p.y * CELL_SIZE
                g.fillStyle(0x5f9792, 0.22)
                g.fillRoundedRect(x + 2, y + 2, 36, 36, 5)
                if (underWater.has(`${p.x},${p.y}`)) continue // sous l'eau : pas de repère qui transparaîtrait
                g.lineStyle(1, 0x9fd3dc, 0.6)
                g.strokeRoundedRect(x + 3.5, y + 3.5, 33, 33, 5)
                let seed = p.x * 31 + p.y * 17
                const r = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
                for (let i = 0; i < 3; i++) {
                    const rx = Math.round(x + 8 + r() * 22), ry = Math.round(y + 14 + r() * 18)
                    g.lineStyle(1, 0x9cb85e, 0.95)
                    g.lineBetween(rx, ry, rx - 1, ry - 7); g.lineBetween(rx + 2, ry, rx + 3, ry - 6); g.lineBetween(rx + 4, ry, rx + 4, ry - 5)
                    g.fillStyle(0x6b4a2b, 1); g.fillRect(rx - 2, ry - 10, 2, 4)
                }
                g.lineStyle(1.5, 0xd2eef2, 0.85)
                g.beginPath(); g.moveTo(x + 22, y + 32); g.lineTo(x + 25, y + 30); g.lineTo(x + 28, y + 32); g.lineTo(x + 31, y + 30); g.lineTo(x + 34, y + 32); g.strokePath()
            }
            const textureKey = `season-overlay-${this.activeMapId}`
            if (this.textures.exists(textureKey)) (this.textures.get(textureKey) as Phaser.Textures.CanvasTexture).getContext().clearRect(0, 0, 800, 640)
            g.generateTexture(textureKey, 800, 640)
            g.destroy()
            if (!this.terrainLayer) this.terrainLayer = this.add.image(0, 0, textureKey).setOrigin(0, 0).setDepth(0.3)

            // Berges que la prochaine crue noiera : surbrillance qui pulse.
            const a = this.make.graphics({ x: 0, y: 0 }, false)
            for (const p of alertCells) {
                const x = p.x * CELL_SIZE, y = p.y * CELL_SIZE
                a.fillStyle(0x9fd8e8, 0.22)
                a.fillRoundedRect(x + 2, y + 2, 36, 36, 5)
                a.lineStyle(2, 0xe8f8ff, 0.95)
                a.strokeRoundedRect(x + 3, y + 3, 34, 34, 5)
            }
            const alertKey = 'season-bank-alert'
            if (this.textures.exists(alertKey)) (this.textures.get(alertKey) as Phaser.Textures.CanvasTexture).getContext().clearRect(0, 0, 800, 640)
            a.generateTexture(alertKey, 800, 640)
            a.destroy()
            if (!this.bankAlertLayer) this.bankAlertLayer = this.add.image(0, 0, alertKey).setOrigin(0, 0).setDepth(0.31)
            this.tweens.killTweensOf(this.bankAlertLayer)
            this.bankAlertLayer.setAlpha(1)
            if (alertCells.length > 0) this.tweens.add({ targets: this.bankAlertLayer, alpha: 0.25, duration: 800, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' })

            // Crue : l'eau monte sur les berges noyées sous une averse ; la vague qui la
            // précède, une bruine l'annonce. Retour au calme à la décrue. Grêle : quelques
            // grêlons l'annoncent, puis une vraie averse de grêle pendant la vague.
            this.setFloodWater(floodCells)
            this.setRain(flooded ? 'storm' : forecastFlood ? 'drizzle' : 'none')
            this.setHail(hail ? 'storm' : forecastHail ? 'light' : 'none')
        } else {
            // Boue et brume : celles de la vague en cours, sinon celles annoncées pour la prochaine.
            this.setMud(state ? state.mud ?? [] : this.terrainForecast?.affectedCells ?? [])
            this.setFog(state ? state.fog : this.terrainForecast?.fogCells ?? [])
        }

        // Tours suspendues par la crue : pieds dans l'eau (ronds qui ondulent), un peu
        // estompées ; restaurées à la décrue.
        const disabled = new Set(state?.disabledTowers ?? [])
        for (const [id, sprite] of this.towerSprites) {
            sprite.setAlpha(disabled.has(id) ? 0.72 : 1)
            this.towerWeapons.get(id)?.setAlpha(disabled.has(id) ? 0.72 : 1)
        }
        this.syncFloodWakes(disabled)
        // Pas de bandeau d'avertissement : le plateau montre tout (berges qui clignotent,
        // bruine, grêlons, boue, brume) et les règles passent par les bulles de conseils.
    }

    /**
     * Flaques de boue : une flaque organique par groupe de cases de boue voisines —
     * bord détrempé plus sombre, creux humides, reflets, empreintes et feuilles mortes
     * collées. Pseudo-aléatoire à graine fixe : même dessin à chaque fois.
     */
    private paintMud(g: Phaser.GameObjects.Graphics, cells: Cell[]) {
        const left = new Set(cells.map((c) => `${c.x},${c.y}`))
        const patches: Cell[][] = []
        for (const c of cells) {
            if (!left.delete(`${c.x},${c.y}`)) continue
            const patch = [c], queue = [c]
            while (queue.length > 0) {
                const p = queue.pop()!
                for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
                    if (left.delete(`${p.x + dx},${p.y + dy}`)) {
                        const n = { x: p.x + dx, y: p.y + dy }
                        patch.push(n); queue.push(n)
                    }
                }
            }
            patches.push(patch)
        }
        for (const patch of patches) {
            const xs = patch.map((c) => c.x), ys = patch.map((c) => c.y)
            const x0 = Math.min(...xs) * CELL_SIZE + 6, x1 = (Math.max(...xs) + 1) * CELL_SIZE - 6
            const y0 = Math.min(...ys) * CELL_SIZE + 6, y1 = (Math.max(...ys) + 1) * CELL_SIZE - 6
            const w = x1 - x0, h = y1 - y0, area = w * h
            let seed = (x0 * 7919 + y0 * 104729) | 0
            const rnd = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
            const at = (margin: number) => ({ x: x0 + margin + rnd() * (w - 2 * margin), y: y0 + margin + rnd() * (h - 2 * margin) })
            const blobs: { x: number; y: number; w: number; h: number }[] = []
            for (let y = y0 + 10; y <= y1 - 10; y += 9) {
                for (let x = x0 + 10; x <= x1 - 10; x += 9) blobs.push({ x: x + (rnd() - 0.5) * 4, y: y + (rnd() - 0.5) * 4, w: 20 + rnd() * 12, h: 18 + rnd() * 10 })
            }
            g.fillStyle(0x3a2718, 0.85)                                   // bord : terre détrempée
            for (const b of blobs) g.fillEllipse(b.x, b.y, b.w + 7, b.h + 6)
            g.fillStyle(0x573c25, 1)                                      // boue
            for (const b of blobs) g.fillEllipse(b.x, b.y, b.w, b.h)
            g.fillStyle(0x432d1b, 1)                                      // creux humides
            for (let i = 0; i < 2 + area / 900; i++) { const p = at(12); g.fillEllipse(p.x, p.y, 12 + rnd() * 16, 7 + rnd() * 6) }
            g.fillStyle(0xc2aa86, 0.45)                                   // reflets d'eau stagnante
            for (let i = 0; i < 2 + area / 1300; i++) { const p = at(12); g.fillEllipse(p.x, p.y, 5 + rnd() * 7, 1.6) }
            g.fillStyle(0x2c1d12, 0.8)                                    // empreintes des ennemis
            for (let i = 0; i < 3 + area / 700; i++) { const p = at(8); g.fillEllipse(p.x, p.y, 5, 3.5); g.fillEllipse(p.x + 7, p.y + 4, 5, 3.5) }
            for (let i = 0; i < 2 + area / 1000; i++) {                   // feuilles mortes collées
                const p = at(6)
                g.fillStyle([0xc8642a, 0xe2a548, 0x9a3b1d][Math.floor(rnd() * 3)], 0.9)
                g.fillRect(Math.round(p.x), Math.round(p.y), 3, 2)
            }
        }
    }

    /**
     * Boue de la vague : quand ses flaques changent de place, une averse passe quelques
     * secondes ; l'ancienne boue s'efface pendant que la nouvelle se forme. Au premier
     * affichage de la carte, elle est simplement posée (pas d'averse).
     */
    private setMud(cells: Cell[]) {
        const signature = cells.map((c) => `${c.x},${c.y}`).sort().join(';')
        if (signature === this.mudSignature) return
        const first = this.mudSignature === '' && !this.mudImage
        this.mudSignature = signature
        const old = this.mudImage
        this.mudImage = undefined
        if (cells.length > 0) {
            const g = this.make.graphics({ x: 0, y: 0 }, false)
            this.paintMud(g, cells)
            const key = `mud-${this.mudSerial++}`
            g.generateTexture(key, GRID_WIDTH * CELL_SIZE, GRID_HEIGHT * CELL_SIZE)
            g.destroy()
            const img = this.add.image(0, 0, key).setOrigin(0, 0).setDepth(0.3).setAlpha(first ? 1 : 0)
            if (!first) this.tweens.add({ targets: img, alpha: 1, delay: 900, duration: 1800, ease: 'Sine.easeInOut' })
            this.mudImage = img
        }
        if (old) {
            this.tweens.killTweensOf(old)
            this.tweens.add({
                targets: old, alpha: 0, duration: 1800, ease: 'Sine.easeInOut',
                onComplete: () => {
                    const k = old.texture.key
                    old.destroy()
                    if (this.textures.exists(k)) this.textures.remove(k)
                },
            })
        }
        if (!first) this.rainShower()
    }

    /** Averse passagère (automne) : pluie forte quelques secondes, puis éclaircie. */
    private rainShower() {
        this.setRain('storm')
        this.rainShowerTimer?.remove()
        this.rainShowerTimer = this.time.delayedCall(4200, () => {
            this.rainShowerTimer = undefined
            this.setRain('none')
        })
    }

    /**
     * Brume au sol, sous les unités et les cercles de portée. Les tours
     * touchées portent le pictogramme de brume sur leur socle. Nappe dessinée
     * en basse résolution puis agrandie avec lissage (bords naturellement flous), en
     * deux couches qui dérivent en sens contraires. Quand les bancs se déplacent,
     * l'ancienne nappe s'efface pendant que la nouvelle apparaît.
     */
    private setFog(cells: Cell[]) {
        this.currentFog = new Set(cells.map((c) => `${c.x},${c.y}`))
        const visible = cells.filter((c) => !mapIsCorridor(this.mapDef, c.x, c.y))
        const signature = visible.map((c) => `${c.x},${c.y}`).join(';')
        if (signature === this.fogSignature) return
        this.fogSignature = signature

        const old = this.fogImages
        this.fogImages = []
        if (visible.length > 0) {
            const S = 4, cs = CELL_SIZE / S
            const key = `fog-${this.fogSerial++}`
            const tex = this.textures.createCanvas(key, (GRID_WIDTH * CELL_SIZE) / S, (GRID_HEIGHT * CELL_SIZE) / S)
            const ctx = tex?.getContext()
            if (tex && ctx) {
                const blob = (x: number, y: number, r: number, a: number) => {
                    const grad = ctx.createRadialGradient(x, y, 0, x, y, r)
                    grad.addColorStop(0, `rgba(236, 240, 240, ${a})`)
                    grad.addColorStop(0.55, `rgba(236, 240, 240, ${a})`)
                    grad.addColorStop(1, 'rgba(236, 240, 240, 0)')
                    ctx.fillStyle = grad
                    ctx.fillRect(x - r, y - r, r * 2, r * 2)
                }
                for (const c of visible) blob((c.x + 0.5) * cs, (c.y + 0.5) * cs, cs * 0.95, 1)
                ctx.globalCompositeOperation = 'destination-out'
                for (const c of visible) {                                  // trouées : nappe irrégulière
                    if (Math.random() < 0.45) blob((c.x + Math.random()) * cs, (c.y + Math.random()) * cs, cs * (0.4 + Math.random() * 0.4), 0.5)
                }
                ctx.fillStyle = 'rgba(0, 0, 0, 0.75)'                       // chemin : léger voile seulement
                for (let y = 0; y < GRID_HEIGHT; y++) for (let x = 0; x < GRID_WIDTH; x++) {
                    if (mapIsCorridor(this.mapDef, x, y)) ctx.fillRect(x * cs, y * cs, cs, cs)
                }
                ctx.globalCompositeOperation = 'source-over'
                tex.refresh()
                tex.setFilter(Phaser.Textures.FilterMode.LINEAR)
                for (const layer of [
                    { alpha: 0.42, x: [-6, 6], y: [0, 0], duration: 7000 },
                    { alpha: 0.26, x: [6, -6], y: [-4, 4], duration: 9500 },
                ]) {
                    const img = this.add.image(0, 0, key).setOrigin(0, 0).setScale(S).setDepth(DEPTH_FOG).setAlpha(0)
                    this.tweens.add({ targets: img, alpha: layer.alpha, duration: 1400, ease: 'Sine.easeInOut' })
                    this.tweens.add({
                        targets: img, x: { from: layer.x[0], to: layer.x[1] }, y: { from: layer.y[0], to: layer.y[1] },
                        duration: layer.duration, yoyo: true, repeat: -1, ease: 'Sine.easeInOut',
                    })
                    this.fogImages.push(img)
                }
            }
        }
        if (old.length > 0) {
            for (const img of old) this.tweens.killTweensOf(img)
            this.tweens.add({
                targets: old, alpha: 0, duration: 1400, ease: 'Sine.easeInOut',
                onComplete: () => {
                    const k = old[0].texture.key
                    for (const img of old) img.destroy()
                    if (this.textures.exists(k)) this.textures.remove(k)
                },
            })
        }
        // Les portées affichées dépendent de la brume.
        this.refreshFocus()
        if (this.buildPreviewType) this.drawBuildPreview()
    }

    /** Portée perdue par une tour posée sur cette case (brume de la vague affichée). */
    private fogPenaltyAt(x: number, y: number) {
        return this.currentFog.has(`${x},${y}`) ? getSeasonalRules().fogRangePenalty : 0
    }

    /**
     * Crue : le lac déborde sur les berges noyées de cette crue (le sens change d'une
     * crue à l'autre). Une nappe par groupe de berges, peinte une fois par sens —
     * profonde côté lac (même bleu que lui, la jonction disparaît), claire côté terre,
     * rive festonnée d'écume sur une bande de terre mouillée — et un calque de reflets
     * qui scintille par-dessus. À la montée, l'eau s'étale depuis le lac ; à la décrue,
     * elle s'y retire.
     */
    private setFloodWater(cells: Cell[]) {
        const on = cells.length > 0
        const signature = cells.map((c) => `${c.x},${c.y}`).sort().join(';')
        if (on && signature !== this.floodSignature) {
            // Nouveau sens : les nappes de la crue précédente (déjà retirées) sont remplacées.
            for (const l of this.floodLayers) { this.tweens.killTweensOf([l.water, l.glints]); l.water.destroy(); l.glints.destroy() }
            this.floodLayers = []
            this.floodSignature = signature
            this.buildFloodLayers(cells)
        }
        for (const layer of this.floodLayers) {
            this.tweens.killTweensOf([layer.water, layer.glints])
            const grow = layer.axis === 'x' ? { scaleX: 1 } : { scaleY: 1 }
            const shrink = layer.axis === 'x' ? { scaleX: 0.12 } : { scaleY: 0.12 }
            if (on) {
                this.tweens.add({ targets: layer.water, ...grow, alpha: 1, duration: 2200, ease: 'Cubic.easeOut' })
                this.tweens.add({
                    targets: layer.glints, ...grow, alpha: 0.9, duration: 2200, ease: 'Cubic.easeOut',
                    onComplete: () => {
                        // Reflets : scintillent et glissent doucement, comme sur une eau qui bouge.
                        this.tweens.add({ targets: layer.glints, alpha: 0.3, duration: 1300, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' })
                        this.tweens.add({ targets: layer.glints, x: { from: layer.glintX - 3, to: layer.glintX + 3 }, duration: 3200, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' })
                    },
                })
            } else {
                this.tweens.add({ targets: [layer.water, layer.glints], ...shrink, alpha: 0, duration: 1600, ease: 'Sine.easeIn' })
            }
        }
        this.setRipples(cells)
    }

    /** Peint les nappes de crue (une par groupe de berges voisines), cachées au départ. */
    private buildFloodLayers(cells: Cell[]) {
        const key = (x: number, y: number) => `${x},${y}`
        const lake = new Set(this.mapDef.water.map((c) => key(c.x, c.y)))
        const left = new Set(cells.map((c) => key(c.x, c.y)))
        const groups: Cell[][] = []
        for (const c of cells) {
            if (!left.delete(key(c.x, c.y))) continue
            const group = [c], queue = [c]
            while (queue.length > 0) {
                const p = queue.pop()!
                for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
                    if (left.delete(key(p.x + dx, p.y + dy))) { const n = { x: p.x + dx, y: p.y + dy }; group.push(n); queue.push(n) }
                }
            }
            groups.push(group)
        }
        let seed = 5309
        const rnd = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
        groups.forEach((group, gi) => {
            const xs = group.map((c) => c.x), ys = group.map((c) => c.y)
            const M = 12
            const ox = Math.min(...xs) * CELL_SIZE - M, oy = Math.min(...ys) * CELL_SIZE - M
            const rw = (Math.max(...xs) - Math.min(...xs) + 1) * CELL_SIZE, rh = (Math.max(...ys) - Math.min(...ys) + 1) * CELL_SIZE
            const w = rw + 2 * M, h = rh + 2 * M
            // De quel côté est le lac ? L'eau s'étale depuis ce bord.
            const lakeRight = group.some((c) => lake.has(key(c.x + 1, c.y)))
            const lakeLeft = group.some((c) => lake.has(key(c.x - 1, c.y)))
            const lakeBelow = !lakeLeft && !lakeRight && group.some((c) => lake.has(key(c.x, c.y + 1)))
            const lakeAbove = !lakeLeft && !lakeRight && !lakeBelow && group.some((c) => lake.has(key(c.x, c.y - 1)))
            const wkey = `flood-water-${gi}`, gkey = `flood-glints-${gi}`
            for (const k of [wkey, gkey]) if (this.textures.exists(k)) this.textures.remove(k)
            const wtex = this.textures.createCanvas(wkey, w, h), gtex = this.textures.createCanvas(gkey, w, h)
            const ctx = wtex?.getContext(), gctx = gtex?.getContext()
            if (!wtex || !gtex || !ctx || !gctx) return
            // Bord du rectangle d'eau (coordonnées locales) : déborde sur la rive du lac.
            const x0 = M - (lakeLeft ? 8 : 0), x1 = M + rw + (lakeRight ? 8 : 0)
            const y0 = M - (lakeAbove ? 8 : 0), y1 = M + rh + (lakeBelow ? 8 : 0)
            // Bords côté terre, pour festonner la rive.
            const edges: [number, number, number, number][] = []
            if (!lakeAbove) edges.push([x0, y0, x1, y0])
            if (!lakeBelow) edges.push([x0, y1, x1, y1])
            if (!lakeLeft) edges.push([x0, y0, x0, y1])
            if (!lakeRight) edges.push([x1, y0, x1, y1])
            const along = (draw: (x: number, y: number) => void, step: number) => {
                for (const [ax, ay, bx, by] of edges) {
                    const len = Math.hypot(bx - ax, by - ay)
                    for (let d = 0; d <= len; d += step) draw(ax + (bx - ax) * d / len, ay + (by - ay) * d / len)
                }
            }
            const inward = (x: number, y: number, d: number) => [
                x <= x0 + 0.5 ? d : x >= x1 - 0.5 ? -d : 0,
                y <= y0 + 0.5 ? d : y >= y1 - 0.5 ? -d : 0,
            ]
            const disc = (c: CanvasRenderingContext2D, x: number, y: number, r: number) => { c.beginPath(); c.arc(x, y, r, 0, Math.PI * 2); c.fill() }
            // 1) Terre mouillée, un peu au-delà de l'eau.
            ctx.fillStyle = 'rgba(44, 64, 52, 0.42)'
            ctx.fillRect(x0, y0, x1 - x0, y1 - y0)
            along((x, y) => disc(ctx, x, y, 6 + rnd() * 5), 7)
            // 2) Eau : bleu du lac côté lac, plus claire côté terre.
            const grad = lakeLeft ? ctx.createLinearGradient(x0, 0, x1, 0)
                : lakeRight ? ctx.createLinearGradient(x1, 0, x0, 0)
                : lakeAbove ? ctx.createLinearGradient(0, y0, 0, y1)
                : ctx.createLinearGradient(0, y1, 0, y0)
            grad.addColorStop(0, 'rgba(82, 127, 135, 0.97)')
            grad.addColorStop(0.6, 'rgba(92, 140, 150, 0.95)')
            grad.addColorStop(1, 'rgba(110, 160, 168, 0.93)')
            ctx.fillStyle = grad
            const ix0 = x0 + (lakeLeft ? 0 : 3), ix1 = x1 - (lakeRight ? 0 : 3), iy0 = y0 + (lakeAbove ? 0 : 3), iy1 = y1 - (lakeBelow ? 0 : 3)
            ctx.fillRect(ix0, iy0, ix1 - ix0, iy1 - iy0)
            along((x, y) => { const [dx, dy] = inward(x, y, 3); disc(ctx, x + dx, y + dy, 3 + rnd() * 4) }, 6)
            // 3) Zones plus profondes, côté lac.
            ctx.fillStyle = 'rgba(46, 92, 108, 0.28)'
            for (let i = 0; i < group.length; i++) {
                const ex = lakeLeft ? x0 + 6 + rnd() * 14 : lakeRight ? x1 - 6 - rnd() * 14 : x0 + 10 + rnd() * (x1 - x0 - 20)
                const ey = lakeAbove ? y0 + 6 + rnd() * 12 : lakeBelow ? y1 - 6 - rnd() * 12 : y0 + 10 + rnd() * (y1 - y0 - 20)
                ctx.beginPath(); ctx.ellipse(ex, ey, 8 + rnd() * 6, 5 + rnd() * 4, 0, 0, Math.PI * 2); ctx.fill()
            }
            // 4) Vaguelettes en arc.
            ctx.strokeStyle = 'rgba(214, 238, 244, 0.4)'; ctx.lineWidth = 1.5
            for (let y = y0 + 14; y < y1 - 8; y += 15) {
                for (let x = x0 + 8 + rnd() * 10; x < x1 - 12; x += 20 + rnd() * 8) {
                    ctx.beginPath(); ctx.moveTo(x, y); ctx.quadraticCurveTo(x + 4, y - 3, x + 8, y); ctx.stroke()
                }
            }
            // 5) Écume le long de la rive.
            along((x, y) => {
                if (rnd() < 0.35) return                                     // écume irrégulière
                ctx.fillStyle = rnd() < 0.5 ? 'rgba(240, 248, 250, 0.8)' : 'rgba(220, 238, 242, 0.5)'
                const [dx, dy] = inward(x, y, 4)
                ctx.fillRect(x + dx + (rnd() - 0.5) * 2, y + dy + (rnd() - 0.5) * 2, 2 + Math.round(rnd()), 1 + Math.round(rnd()))
            }, 6)
            wtex.refresh()
            // Reflets (calque séparé, scintillant).
            for (let i = 0; i < group.length * 4; i++) {
                gctx.fillStyle = rnd() < 0.3 ? 'rgba(255, 255, 255, 0.95)' : 'rgba(225, 244, 250, 0.75)'
                gctx.fillRect(x0 + 6 + rnd() * (x1 - x0 - 12), y0 + 6 + rnd() * (y1 - y0 - 12), 2 + Math.round(rnd() * 3), 1)
            }
            gtex.refresh()
            // Origine sur le bord du lac : l'eau s'étale depuis lui (scaleX ou scaleY).
            const axis: 'x' | 'y' = lakeAbove || lakeBelow ? 'y' : 'x'
            const originX = lakeLeft ? 0 : lakeRight ? 1 : 0.5, originY = lakeAbove ? 0 : lakeBelow ? 1 : 0
            const px = ox + w * originX, py = oy + h * originY
            const scale = axis === 'x' ? [0.12, 1] : [1, 0.12]
            const water = this.add.image(px, py, wkey).setOrigin(originX, originY).setDepth(DEPTH_WATER).setAlpha(0).setScale(scale[0], scale[1])
            const glints = this.add.image(px, py, gkey).setOrigin(originX, originY).setDepth(DEPTH_WATER + 0.005).setAlpha(0).setScale(scale[0], scale[1])
            this.floodLayers.push({ water, glints, glintX: px, axis })
        })
    }

    /** Tours des berges sous l'eau : ronds d'eau qui ondulent autour de leur pied. */
    private syncFloodWakes(ids: Set<string>) {
        for (const [id, wake] of this.floodWakes) {
            if (ids.has(id) && this.towerSprites.has(id)) continue
            this.tweens.killTweensOf(wake)
            wake.destroy()
            this.floodWakes.delete(id)
        }
        if (ids.size === 0) return
        if (!this.textures.exists('fx-wake')) {
            const tex = this.textures.createCanvas('fx-wake', 52, 20)
            const ctx = tex?.getContext()
            if (tex && ctx) {
                ctx.fillStyle = 'rgba(120, 176, 190, 0.35)'
                ctx.beginPath(); ctx.ellipse(26, 10, 24, 8, 0, 0, Math.PI * 2); ctx.fill()
                ctx.strokeStyle = 'rgba(236, 248, 252, 0.9)'; ctx.lineWidth = 1.5
                ctx.beginPath(); ctx.ellipse(26, 10, 23, 7.5, 0, 0, Math.PI * 2); ctx.stroke()
                ctx.strokeStyle = 'rgba(236, 248, 252, 0.5)'; ctx.lineWidth = 1
                ctx.beginPath(); ctx.ellipse(26, 10, 16, 5, 0, 0, Math.PI * 2); ctx.stroke()
                tex.refresh()
            }
        }
        for (const id of ids) {
            const sprite = this.towerSprites.get(id)
            if (!sprite || this.floodWakes.has(id)) continue
            const wake = this.add.image(sprite.x, sprite.y - 5, 'fx-wake').setDepth(sprite.depth - 0.0005).setAlpha(0)
            this.tweens.add({ targets: wake, alpha: 0.9, duration: 1200 })
            this.tweens.add({ targets: wake, scaleX: 1.12, scaleY: 1.15, duration: 1300, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' })
            this.floodWakes.set(id, wake)
        }
    }

    /**
     * Grêle (printemps) : grêlons qui tombent droit et rebondissent au sol. Quelques-uns
     * la vague qui l'annonce, une vraie averse de grêle pendant la vague (ennemis +25 %
     * de dégâts subis). Images réutilisées, comme la pluie.
     */
    private setHail(level: 'none' | 'light' | 'storm') {
        if (level === this.hailLevel) return
        this.hailLevel = level
        const count = level === 'storm' ? 110 : level === 'light' ? 16 : 0
        if (count > 0 && !this.textures.exists('fx-hail')) {
            // Grêlon qui tombe vite : bille blanche avec une courte traînée (≠ flocon).
            const tex = this.textures.createCanvas('fx-hail', 4, 10)
            const ctx = tex?.getContext()
            if (tex && ctx) {
                const grad = ctx.createLinearGradient(0, 0, 0, 7)
                grad.addColorStop(0, 'rgba(220, 236, 246, 0)')
                grad.addColorStop(1, 'rgba(220, 236, 246, 0.7)')
                ctx.fillStyle = grad; ctx.fillRect(1, 0, 2, 7)
                ctx.fillStyle = 'rgba(200, 222, 236, 0.95)'; ctx.fillRect(0, 7, 4, 2); ctx.fillRect(1, 6, 2, 4)
                ctx.fillStyle = '#ffffff'; ctx.fillRect(1, 7, 2, 2)
                tex.refresh()
            }
            const dot = this.textures.createCanvas('fx-hail-dot', 3, 3)
            const dctx = dot?.getContext()
            if (dot && dctx) { dctx.fillStyle = '#ffffff'; dctx.fillRect(1, 0, 1, 3); dctx.fillRect(0, 1, 3, 1); dot.refresh() }
        }
        const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
        while (this.hailStones.length < count) {
            const img = this.add.image(0, 0, 'fx-hail').setDepth(DEPTH_RAIN).setScale(0.8 + Math.random() * 0.6)
            this.hailStones.push({ img, x: Math.random() * w, y: Math.random() * h, v: 650 + Math.random() * 250, land: 40 + Math.random() * (h - 40) })
        }
        this.hailStones.forEach((s, i) => s.img.setVisible(i < count))
        this.hailVisible = count
        if (!this.hailShade) {
            if (!this.textures.exists('fx-px')) {
                const tex = this.textures.createCanvas('fx-px', 4, 4)
                const ctx = tex?.getContext()
                if (tex && ctx) { ctx.fillStyle = '#ffffff'; ctx.fillRect(0, 0, 4, 4); tex.refresh() }
            }
            this.hailShade = this.add.image(0, 0, 'fx-px').setOrigin(0, 0).setDisplaySize(w, h)
                .setTint(0x2c3a4a).setAlpha(0).setDepth(DEPTH_RAIN - 1)
        }
        this.tweens.killTweensOf(this.hailShade)
        this.tweens.add({ targets: this.hailShade, alpha: level === 'storm' ? 0.16 : 0, duration: 1200 })
    }

    /** Fait tomber les grêlons ; une partie rebondit en touchant le sol. */
    private updateHail(delta: number) {
        if (this.hailVisible === 0) return
        const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
        const dt = Math.min(delta, 50) / 1000
        for (let i = 0; i < this.hailVisible; i++) {
            const s = this.hailStones[i]
            s.y += s.v * dt
            if (s.y >= s.land) {
                if (Math.random() < 0.3) this.hailBounce(s.x, s.land)
                s.y = -10 - Math.random() * 80; s.x = Math.random() * w; s.land = 40 + Math.random() * (h - 40)
            }
            s.img.setPosition(s.x, s.y)
        }
    }

    /** Petit rebond blanc là où un grêlon touche le sol. */
    private hailBounce(x: number, y: number) {
        if (this.hailBounces.length < 24) this.hailBounces.push(this.add.image(0, 0, 'fx-hail-dot').setDepth(DEPTH_PUDDLES + 0.02))
        const b = this.hailBounces[this.hailBounceNext++ % this.hailBounces.length]
        this.tweens.killTweensOf(b)
        b.setPosition(x, y).setAlpha(1).setScale(1)
        this.tweens.add({ targets: b, y: y - 7, alpha: 0, scale: 0.6, duration: 280, ease: 'Quad.easeOut' })
    }

    /** Impacts de pluie sur l'eau de crue : petits cercles qui s'élargissent pendant l'averse. */
    private setRipples(cells: Cell[]) {
        this.rippleCells = cells
        if (cells.length === 0) { this.rippleTimer?.remove(); this.rippleTimer = undefined; return }
        if (this.rippleTimer) return
        this.ensureRippleTexture()
        let next = 0
        this.rippleTimer = this.time.addEvent({
            delay: 90, loop: true, callback: () => {
                if (this.ripples.length < 16) this.ripples.push(this.add.image(0, 0, 'fx-ripple').setDepth(DEPTH_WATER + 0.01))
                const ripple = this.ripples[next++ % this.ripples.length]
                const cell = this.rippleCells[Math.floor(Math.random() * this.rippleCells.length)]
                if (!cell) return
                ripple.setPosition(cell.x * CELL_SIZE + 6 + Math.random() * (CELL_SIZE - 12), cell.y * CELL_SIZE + 9 + Math.random() * (CELL_SIZE - 18))
                    .setScale(0.3).setAlpha(0.9)
                this.tweens.killTweensOf(ripple)
                this.tweens.add({ targets: ripple, scale: 1.5, alpha: 0, duration: 650, ease: 'Quad.easeOut' })
            },
        })
    }

    /** Rond de pluie (ellipse claire), partagé par l'eau de crue et les flaques. */
    private ensureRippleTexture() {
        if (this.textures.exists('fx-ripple')) return
        const tex = this.textures.createCanvas('fx-ripple', 16, 8)
        const ctx = tex?.getContext()
        if (tex && ctx) {
            ctx.strokeStyle = 'rgba(225, 242, 250, 0.9)'
            ctx.lineWidth = 1
            ctx.beginPath(); ctx.ellipse(8, 4, 7, 3, 0, 0, Math.PI * 2); ctx.stroke()
            tex.refresh()
        }
    }

    /**
     * Flaques (printemps) : parsèment la route et les abords quand il pleut — à moitié
     * marquées sous la bruine, franches sous l'averse — puis sèchent lentement. Dessinées
     * une seule fois (canvas), jamais sur le lac, les berges ou les arbres ; ronds de
     * pluie dessus tant qu'il pleut.
     */
    private setPuddles(level: 'none' | 'drizzle' | 'storm') {
        if (!this.puddles) {
            if (level === 'none') return
            const key = `rain-puddles-${this.activeMapId}`
            const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
            const tex = this.textures.exists(key) ? undefined : this.textures.createCanvas(key, w, h)
            const ctx = tex?.getContext()
            this.puddleSpots = []
            let seed = 7331
            const rnd = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff)
            const flood = new Set(this.mapDef.bankCells.map((c) => `${c.x},${c.y}`))
            const gates = [...mapLaneStarts(this.mapDef), mapCastle(this.mapDef)]
            const cells: Cell[] = []
            for (let tries = 0; cells.length < 34 && tries < 600; tries++) {
                const x = Math.floor(rnd() * GRID_WIDTH), y = TOP_RESERVED_ROWS + Math.floor(rnd() * (GRID_HEIGHT - TOP_RESERVED_ROWS))
                const road = mapIsCorridor(this.mapDef, x, y)
                if (!road && !mapIsBuildable(this.mapDef, x, y)) continue          // zones mortes : arbres
                if (!road && rnd() < 0.6) continue                                 // surtout dans les ornières
                const box = this.mapDef.lake
                const lake = box != null && x >= box.x0 && x <= box.x1 && y >= box.y0 && y <= box.y1
                if (lake || (this.activeMapId === 'spring' && flood.has(`${x},${y}`))) continue
                if (gates.some((g) => Math.max(Math.abs(g.x - x), Math.abs(g.y - y)) <= 1)) continue
                if (cells.some((c) => Math.abs(c.x - x) + Math.abs(c.y - y) < 2)) continue
                cells.push({ x, y })
            }
            for (const c of cells) {
                const px = c.x * CELL_SIZE + 10 + rnd() * 20, py = c.y * CELL_SIZE + 12 + rnd() * 16
                const rw = 9 + rnd() * 10, rh = 4 + rnd() * 3
                const lobes = [[0, 0, 1], [rw * 0.55, rh * 0.4, 0.6], [-rw * 0.5, -rh * 0.3, 0.55]]
                this.puddleSpots.push({ x: px, y: py, rw, rh })
                if (!ctx) continue
                ctx.fillStyle = 'rgba(46, 58, 52, 0.5)'                             // terre mouillée
                for (const [dx, dy, k] of lobes) { ctx.beginPath(); ctx.ellipse(px + dx, py + dy, rw * k + 3, rh * k + 2, 0, 0, Math.PI * 2); ctx.fill() }
                ctx.fillStyle = this.activeMapId === 'autumn' ? 'rgba(122, 136, 130, 0.78)' : 'rgba(112, 152, 170, 0.8)' // eau : reflet du ciel (troublée en automne)
                for (const [dx, dy, k] of lobes) { ctx.beginPath(); ctx.ellipse(px + dx, py + dy, rw * k, rh * k, 0, 0, Math.PI * 2); ctx.fill() }
                ctx.fillStyle = 'rgba(214, 236, 244, 0.65)'                         // éclat
                ctx.fillRect(px - rw * 0.45, py - rh * 0.4, rw * 0.5, 1.5)
            }
            tex?.refresh()
            this.puddles = this.add.image(0, 0, key).setOrigin(0, 0).setDepth(DEPTH_PUDDLES).setAlpha(0)
        }
        this.tweens.killTweensOf(this.puddles)
        this.tweens.add({
            targets: this.puddles, alpha: level === 'storm' ? 1 : level === 'drizzle' ? 0.55 : 0,
            duration: level === 'none' ? 6000 : 3000, ease: 'Sine.easeInOut',
        })
        this.puddleRippleTimer?.remove()
        this.puddleRippleTimer = undefined
        if (level === 'none' || this.puddleSpots.length === 0) return
        this.ensureRippleTexture()
        let next = 0
        this.puddleRippleTimer = this.time.addEvent({
            delay: level === 'storm' ? 110 : 320, loop: true, callback: () => {
                if (this.puddleRipples.length < 12) this.puddleRipples.push(this.add.image(0, 0, 'fx-ripple').setDepth(DEPTH_PUDDLES + 0.01))
                const ripple = this.puddleRipples[next++ % this.puddleRipples.length]
                const spot = this.puddleSpots[Math.floor(Math.random() * this.puddleSpots.length)]
                ripple.setPosition(spot.x + (Math.random() - 0.5) * spot.rw, spot.y + (Math.random() - 0.5) * spot.rh).setScale(0.2).setAlpha(0.8)
                this.tweens.killTweensOf(ripple)
                this.tweens.add({ targets: ripple, scale: 0.9, alpha: 0, duration: 520, ease: 'Quad.easeOut' })
            },
        })
    }

    /**
     * Pluie (printemps) : gouttes = petites Images inclinées, réutilisées (même système
     * que le sable et la neige) ; un voile sombre accompagne l'averse.
     */
    private setRain(level: 'none' | 'drizzle' | 'storm') {
        if (level === this.rainLevel) return
        this.rainLevel = level
        const count = level === 'storm' ? 170 : level === 'drizzle' ? 45 : 0
        if (count > 0 && !this.textures.exists('fx-rain')) {
            const tex = this.textures.createCanvas('fx-rain', 2, 14)
            const ctx = tex?.getContext()
            if (tex && ctx) {
                const grad = ctx.createLinearGradient(0, 0, 0, 14)
                grad.addColorStop(0, 'rgba(210, 228, 255, 0)')
                grad.addColorStop(1, 'rgba(210, 228, 255, 0.95)')
                ctx.fillStyle = grad
                ctx.fillRect(0, 0, 2, 14)
                tex.refresh()
            }
        }
        const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
        while (this.rainDrops.length < count) {
            const x = Math.random() * (w + 40) - 20, y = Math.random() * h
            const img = this.add.image(x, y, 'fx-rain').setDepth(DEPTH_RAIN).setAngle(RAIN_ANGLE)
                .setAlpha(0.35 + Math.random() * 0.4).setScale(1, 0.8 + Math.random() * 0.6)
            this.rainDrops.push({ img, x, y, v: 520 + Math.random() * 260 })
        }
        this.rainDrops.forEach((d, i) => d.img.setVisible(i < count))
        this.rainVisible = count

        if (!this.rainShade) {
            if (!this.textures.exists('fx-px')) {
                const tex = this.textures.createCanvas('fx-px', 4, 4)
                const ctx = tex?.getContext()
                if (tex && ctx) { ctx.fillStyle = '#ffffff'; ctx.fillRect(0, 0, 4, 4); tex.refresh() }
            }
            this.rainShade = this.add.image(0, 0, 'fx-px').setOrigin(0, 0).setDisplaySize(w, h)
                .setTint(0x18263a).setAlpha(0).setDepth(DEPTH_RAIN - 1)
        }
        this.tweens.killTweensOf(this.rainShade)
        this.tweens.add({ targets: this.rainShade, alpha: level === 'storm' ? 0.22 : level === 'drizzle' ? 0.07 : 0, duration: 1500 })
        this.setPuddles(level)
    }

    /** Fait tomber les gouttes visibles (appelé chaque frame par update()). */
    private updateRain(delta: number) {
        if (this.rainVisible === 0) return
        const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
        const dt = Math.min(delta, 50) / 1000
        const drift = Math.tan(Phaser.Math.DegToRad(RAIN_ANGLE))
        for (let i = 0; i < this.rainVisible; i++) {
            const d = this.rainDrops[i]
            d.y += d.v * dt
            d.x -= d.v * dt * drift
            if (d.y > h + 14) { d.y = -14; d.x = Math.random() * (w + 40) - 20 }
            if (d.x < -20) d.x += w + 40
            d.img.setPosition(d.x, d.y)
        }
    }

    startCoop() {
        this.coopActive = true
    }

    /**
     * Reçoit un snapshot serveur (~8 Hz) : réconcilie les tours, déclenche les
     * effets de tir du tick, et met à jour le buffer d'ennemis interpolé par
     * update(). Les ennemis disparus sont classés mort/arrivée pour rejouer la
     * bonne animation (le snapshot ne porte pas l'info explicitement).
     */
    pushCoopSnapshot(
        enemies: EnemySnapshot[],
        towers: { id: string; type: string; x: number; y: number; level: number; hp?: number; maxHp?: number }[],
        shots: { fromX: number; fromY: number; toX: number; toY: number }[],
        terrain?: TerrainSnapshot,
        sieges: Siege[] = [],
    ) {
        this.playSieges(sieges)
        // Tours : réutilise le rendu solo (sprites, base+arme, PV…).
        this.drawTowers(towers.map((t) => ({
            id: t.id, type: t.type as TowerData['type'], x: t.x, y: t.y, level: t.level, hp: t.hp, maxHp: t.maxHp,
        })))

        this.renderTerrainState(terrain)

        // Diff ennemis pour distinguer morts (tués) et arrivées (au château).
        const prevEnemies = this.coopCurr?.enemies ?? []
        const currIds = new Set(enemies.map((e) => e.id))
        const deaths: string[] = []
        const reached = new Set<string>()
        for (const e of prevEnemies) {
            if (currIds.has(e.id)) continue
            const distToCastle = Math.hypot(e.x - this.pathEnd.x, e.y - this.pathEnd.y)
            if (distToCastle <= 1.3) reached.add(e.id)
            else deaths.push(e.id)
        }
        this.coopDeaths = deaths
        this.coopReached = reached
        this.coopPrev = this.coopCurr
        this.coopCurr = { enemies, t: performance.now() }

        // Tirs du tick : mêmes projectiles / impacts / sons que le solo.
        const towerByCell = new Map(towers.map((t) => [`${t.x},${t.y}`, t]))
        for (const sh of shots) this.renderCoopShot(sh, towerByCell)
    }

    /** Effet visuel + sonore d'un tir coop (tour → ennemi), par type de tour. */
    private renderCoopShot(
        sh: { fromX: number; fromY: number; toX: number; toY: number },
        towerByCell: Map<string, { id: string; type: string }>,
    ) {
        const tower = towerByCell.get(`${sh.fromX},${sh.fromY}`)
        const source = tower && this.towersById.get(tower.id)
        const tx = (sh.toX + .5) * CELL_SIZE, ty = (sh.toY + .5) * CELL_SIZE
        if (source) this.shoot(source, tx, ty, Math.floor(this.time.now / TICK_DELAY_MS))
        else this.launch('castle', 1, (sh.fromX + .5) * CELL_SIZE, (sh.fromY + .5) * CELL_SIZE, tx, ty)
    }

    drawTowers(towers: TowerData[]) {
        if (!this.towersGraphics) {
            // Scène pas encore initialisée : mémoriser pour rejouer en fin de
            // create() plutôt que de perdre silencieusement l'affichage.
            this.pendingTowers = towers
            return
        }
        this.towersGraphics.clear()

        // Pastilles : on note celles redessinées ce tour-ci, les autres sont
        // détruites en fin de méthode.
        this.pipsDrawn.clear()

        this.towersById.clear()
        // Copie défensive : playWave met à jour les PV en direct (voir renderTick)
        // sur les objets de towersById — cloner isole ces mutations d'animation
        // des données React/Zustand, qui restent la copie de référence jusqu'au
        // refetch de fin de vague.
        towers.forEach((tower) => this.towersById.set(tower.id, { ...tower }))

        // Réconcilie les sprites de tours : retire ceux dont la tour n'existe plus.
        const present = new Set(towers.map((t) => t.id))
        for (const [id, sprite] of this.towerSprites) {
            if (!present.has(id)) {
                sprite.destroy()
                this.towerSprites.delete(id)
                this.towerWeapons.get(id)?.destroy()
                this.towerWeapons.delete(id)
                this.poses.delete(id)
                this.magicFxTick.delete(id)
            }
        }

        this.towersById.forEach((tower) => {
            const px = tower.x * CELL_SIZE
            const py = tower.y * CELL_SIZE
            const level = tower.level ?? 1
            const pose = towerPose(tower.type, level)
            if (pose || tower.type === 'WALL') {
                const previous = this.poses.get(tower.id)
                let base = this.towerSprites.get(tower.id)
                if (!base) {
                    const parts = this.createTowerParts(tower.type, level)
                    base = parts.base
                    this.towerSprites.set(tower.id, base)
                    if (parts.weapon) this.towerWeapons.set(tower.id, parts.weapon)
                }
                const weapon = this.towerWeapons.get(tower.id)
                if (pose && previous?.level !== level) {
                    base.setFrame(pose.row * frames)
                    weapon?.setFrame((pose.row + weaponOffset) * frames)
                    this.poses.set(tower.id, { row: pose.row, level, phase: tower.x*7 + tower.y*3, fired: -Infinity, duration: 1 })
                    // Aucun feu d'artifice sur une reprise de partie ou un snapshot identique.
                    if (previous && level > previous.level) this.battle.promotion(px+20, py+38, tower.type, level)
                }
                const topY = this.placeTowerParts(tower.type, tower.x, tower.y, base, weapon, level)
                this.drawTowerMarkers(tower, px, topY)
                return
            }

            // Repli géométrique (type sans sprite) : carré coloré.
            this.towersGraphics.fillStyle(TOWER_COLORS[tower.type] ?? 0xffffff, 1)
            this.towersGraphics.fillRect(px + 4, py + 4, CELL_SIZE - 8, CELL_SIZE - 8)
            this.drawTowerMarkers(tower, px, py)
        })

        for (const [id, pips] of this.towerPips) {
            if (this.pipsDrawn.has(id)) continue
            pips.destroy()
            this.towerPips.delete(id)
        }

        // Pose, amélioration (portée), destruction en combat : la tour survolée ou
        // sélectionnée a pu changer → survol, repères et aperçu remis à jour.
        this.syncHoveredTower()
        this.refreshFocus()
        if (this.buildPreviewType) this.drawBuildPreview()
    }

    /** Le fantôme de pose et les tours utilisent exactement le même atlas. */
    private createTowerParts(type: string, level = 1): {
        base: Phaser.GameObjects.Image | Phaser.GameObjects.Sprite
        weapon?: Phaser.GameObjects.Sprite
    } {
        const pose = towerPose(type, level)
        if (!pose) {
            const base = this.add.image(0, 0, 'tower-WALL').setOrigin(.5)
            base.setScale(CELL_SIZE * WALL_WIDTH / base.width)
            return { base }
        }
        const base = this.add.image(0, 0, 'fortifications', pose.row * frames).setOrigin(.5, 1)
        const weapon = pose.rotates
            ? this.add.sprite(0, 0, 'fortifications', (pose.row + weaponOffset) * frames).setOrigin(.5)
            : undefined
        return { base, weapon }
    }

    private animateDefenses(now: number) {
        if (now - this.lastPose < 30) return
        this.lastPose = now
        const still = this.reducedMotion.matches
        for (const [id, pose] of this.poses) {
            const weapon = this.towerWeapons.get(id)
            const base = this.towerSprites.get(id)
            const elapsed = now - pose.fired
            const shooting = !still && elapsed < pose.duration
            const idle = still ? 0 : (Math.floor(now / 125) + pose.phase) % frames
            const index = (pose.row + (!weapon && shooting ? weaponOffset : 0)) * frames + idle
            if (base && Number(base.frame.name) !== index) base.setFrame(index)
            if (!weapon) continue
            const shot = shooting ? Math.floor(frames * elapsed / pose.duration) : 0
            const step = (pose.row + weaponOffset) * frames + shot
            if (Number(weapon.frame.name) !== step) weapon.setFrame(step)
        }
    }

    /**
     * Place une tour sur sa case (position, profondeur, orientation du mur) et
     * renvoie le haut de son sprite — où se calent barre de vie, pastilles et
     * étiquette d'aperçu.
     */
    private placeTowerParts(
        type: string, cellX: number, cellY: number,
        base: Phaser.GameObjects.Image | Phaser.GameObjects.Sprite,
        weapon?: Phaser.GameObjects.Sprite, level = 1,
    ): number {
        const px = cellX * CELL_SIZE, py = cellY * CELL_SIZE
        if (type === 'WALL') {
            // Mur : barricade CENTRÉE, orientée selon la direction du chemin à sa
            // case pour que les pointes (vers le HAUT dans le sprite d'origine)
            // fassent face au flux d'ennemis. Sur le serpentin les ennemis arrivent
            // par la gauche (voie haute), la droite (voie médiane) ou le haut
            // (descentes) — l'angle s'adapte donc au lieu d'être figé.
            const { dx, dy } = mapPathDir(this.mapDef, cellX, cellY)
            // Pointes = sens OPPOSÉ au déplacement (face aux assaillants).
            base.setAngle(dx > 0 ? -90 : dx < 0 ? 90 : dy < 0 ? 180 : 0)
            // Au ras du sol : trié sur le milieu de sa case.
            base.setPosition(px + CELL_SIZE / 2, py + CELL_SIZE / 2).setDepth(unitDepth(cellY + 0.5))
            return py
        }
        const footY = py + CELL_SIZE - 1
        const depth = unitDepth(cellY + 1)
        base.setPosition(px + CELL_SIZE / 2, footY).setDepth(depth)
        const pose = towerPose(type, level)
        if (weapon && pose) {
            weapon.setPosition(base.x, footY - height + pose.pivot).setDepth(depth + .001)
        }
        return footY - base.displayHeight + (pose ? Math.max(0, pose.pivot - 20) : 0)
    }

    /**
     * Repères au-dessus d'une structure, calés sur le HAUT de son sprite (topY)
     * plutôt que sur sa case : barre de vie si elle est endommagée, puis pastilles
     * de palier (✦) d'une tour améliorée (niveau ≥ 2), réutilisées d'un redraw à
     * l'autre (voir towerPips).
     */
    private drawTowerMarkers(tower: TowerData, px: number, topY: number) {
        const barShown = this.drawStructureHpBar(tower, px, topY - 6)
        const lvl = tower.level ?? 1
        if (lvl < 2 || tower.type === 'WALL') return
        const label = '✦'.repeat(lvl)
        let pips = this.towerPips.get(tower.id)
        if (!pips) {
            pips = this.add.text(0, 0, label, {
                fontFamily: 'monospace', fontSize: '11px', color: '#f2c94c',
            }).setOrigin(0.5, 1).setDepth(6)
            pips.setStroke('#3a2a10', 3)
            this.towerPips.set(tower.id, pips)
        } else if (pips.text !== label) {
            pips.setText(label) // setText retrace la texture : seulement si le niveau change
        }
        pips.setPosition(px + CELL_SIZE / 2, barShown ? topY - 7 : topY - 1)
        this.pipsDrawn.add(tower.id)
    }

    /**
     * Barre de vie de la structure (tour ou mur) — affichée uniquement si elle a
     * déjà subi des dégâts (Sapeur, rayon/pulse de Boss, mêlée contre un mur) ;
     * une structure intacte ou dont le backend n'envoie pas encore hp/maxHp ne
     * l'affiche pas, pour ne pas surcharger l'écran en l'absence de menace.
     * Renvoie true si la barre est dessinée.
     */
    private drawStructureHpBar(tower: TowerData, px: number, barY: number): boolean {
        if (tower.hp == null || tower.maxHp == null || tower.hp >= tower.maxHp) return false

        const hpRatio = tower.maxHp > 0 ? Math.max(0, tower.hp / tower.maxHp) : 0
        const barWidth = CELL_SIZE * 0.8
        const barX = px + CELL_SIZE / 2 - barWidth / 2

        this.towersGraphics.fillStyle(0x0d1021, .95)
        this.towersGraphics.fillRect(barX - 1, barY - 1, barWidth + 2, 6)
        const remaining = Math.min(barWidth, Math.max(0, Math.round(barWidth * hpRatio)))
        this.towersGraphics.fillStyle(hpRatio > .3 ? 0x1ba975 : 0xe43442)
        this.towersGraphics.fillRect(barX, barY, remaining, 4)
        this.towersGraphics.fillStyle(hpRatio > .3 ? 0x8dffc7 : 0xffb079)
        this.towersGraphics.fillRect(barX, barY, remaining, 1)
        return true
    }

    /**
     * Rejoue le journal de ticks d'une vague reçu du backend : un tick = un instant
     * de la simulation (positions des ennemis, vie courante, dégâts au château).
     * Les ennemis sont redessinés à chaque tick à un rythme fixe (TICK_DELAY_MS).
     */
    playWave(
        ticks: TickSnapshot[],
        onTick?: (castleHp: number, enemies: EnemySnapshot[]) => void,
        onComplete?: () => void,
        // Types d'ennemis dont le tuto n'a pas encore été vu : à leur 1re
        // apparition, la vague se met en pause et onNeedTutorial est appelé (voir
        // game/page.tsx). resumeWave() reprend l'animation après « Compris ».
        unseenEnemyTypes?: Set<string>,
        onNeedTutorial?: (type: string) => void,
    ) {
        // Scène pas (ou plus) initialisée : signaler quand même la fin plutôt que
        // de sortir en silence — sinon l'appelant ne reçoit jamais onComplete et
        // l'UI reste verrouillée en "combat en cours" (voir GameCanvas/page).
        if (!this.enemiesGraphics) {
            onComplete?.()
            return
        }
        this.waveTimer?.remove()
        // Remise à zéro de la cadence des éclats de magie : sinon les valeurs de
        // la vague précédente (grands numéros de tick) bloquent les premiers
        // éclats du Mage au début de cette vague-ci (index repart de 0).
        this.magicFxTick.clear()
        this.castleFell = false
        this.seasonalCombat = true
        this.soloPrev = null
        this.soloCurr = null

        let index = 0

        const renderTick = () => {
            if (index >= ticks.length) {
                this.enemiesGraphics.clear()
                this.enemyBarsGraphics.clear()
                this.effectsGraphics.clear()
                this.clearEnemySprites()
                this.waveTimer?.remove()
                this.waveTimer = undefined
                this.waveRender = undefined
                this.soloPrev = null
                this.soloCurr = null
                this.seasonalCombat = false
                this.renderTerrainState()
                onComplete?.()
                return
            }

            const tick = ticks[index]

            // Tuto ennemi : à la 1re apparition d'un type non encore vu, on rend
            // ce tick (l'ennemi devient visible) PUIS on met la vague en pause et
            // on prévient React d'afficher la bulle. resumeWave() reprend ensuite.
            if (unseenEnemyTypes && unseenEnemyTypes.size > 0 && onNeedTutorial) {
                const newType = tick.enemies.map((e) => e.type).find((t) => unseenEnemyTypes.has(t))
                if (newType) {
                    unseenEnemyTypes.delete(newType)
                    this.drawWaveTick(tick, index)
                    onTick?.(tick.castleHp, tick.enemies)
                    index++
                    this.waveTimer?.remove()
                    this.waveTimer = undefined
                    onNeedTutorial(newType)
                    return
                }
            }

            this.drawWaveTick(tick, index)
            onTick?.(tick.castleHp, tick.enemies)
            index++
        }
        this.waveRender = renderTick

        renderTick()
        if (ticks.length > 1) {
            this.waveTimer = this.time.addEvent({ delay: TICK_DELAY_MS, callback: renderTick, loop: true })
        } else if (ticks.length === 1) {
            renderTick()
        }
    }

    /** Reprend la vague mise en pause par le tuto (voir playWave / TutorialBubble). */
    resumeWave() {
        if (this.waveTimer || !this.waveRender) return
        this.waveRender()
        if (this.waveRender) {
            this.waveTimer = this.time.addEvent({ delay: TICK_DELAY_MS, callback: this.waveRender, loop: true })
        }
    }

    /** Dessine un tick de la vague (extrait de playWave pour être réutilisé). */
    private drawWaveTick(tick: TickSnapshot, index: number) {
            this.renderTerrainState(tick.terrain)
            // Dégâts de siège de ce tick (Sapeur ou pulse de Boss) : appliqués en
            // direct aux copies locales (voir towersById) pour que les jauges des
            // tours baissent PENDANT l'animation — sans ça, les dégâts du Boss
            // étaient invisibles jusqu'au refetch de fin de vague et son attaque
            // de zone passait pour purement cosmétique. Une tour détruite doit en
            // plus disparaître immédiatement de l'affichage (et de towersById,
            // sinon drawEffects continuerait de lui trouver une position).
            if (tick.towerDamageEvents.length > 0 || tick.destroyedTowers.length > 0) {
                tick.towerDamageEvents.forEach((event) => {
                    const tower = this.towersById.get(event.towerId)
                    if (tower && tower.hp != null) {
                        tower.hp = Math.max(0, tower.hp - event.damage)
                    }
                })
                tick.destroyedTowers.forEach((towerId) => {
                    // Explosion de destruction à l'emplacement de la tour (réutilise
                    // l'effet de poussière) AVANT de la retirer de l'affichage.
                    const t = this.towersById.get(towerId)
                    if (t) this.spawnImpact('destroy', t.x, t.y, 1.8) // feu = destruction (≠ poussière catapulte)
                    this.towersById.delete(towerId)
                })
                this.drawTowers(Array.from(this.towersById.values()))
                // Copies : la page ne doit pas garder de référence vers les objets
                // que l'animation continue de muter.
                this.onTowersLive?.(Array.from(this.towersById.values(), (t) => ({ ...t })))
            }

            // Le serveur a déjà figé les deux extrémités, y compris au coup fatal.
            const sieges = tick.towerDamageEvents.flatMap(e => e.trace ? [e.trace] : [])
            for (const pulse of tick.bossAbilityEvents) if (pulse.aura) sieges.push(pulse.aura)
            this.playSieges(sieges)
            const reachedIds = new Set(tick.reachedCastle ?? [])

            this.effectsGraphics.clear()
            // Ennemis : dessinés par update(), interpolés depuis le tick précédent.
            this.soloPrev = this.soloCurr
            this.soloCurr = {
                enemies: tick.enemies, t: performance.now(),
                deaths: tick.deaths, reached: reachedIds,
            }
            this.soloSettled = false
            if (tick.damageEvents.length || tick.towerDamageEvents.length || tick.castleAttacks?.length) {
                const targets = attackTargets(tick.enemies, this.soloPrev?.enemies ?? [], tick.deaths)
                this.drawEffects(tick.damageEvents, targets, index)
                this.drawCastleAttacks(tick.castleAttacks ?? [], targets)
            }
            this.drawStunnedTowers(tick.stunnedTowers ?? [])

            // Chute du château : volée d'explosions de feu échelonnées sur la
            // forteresse d'arrivée (une seule fois, voir castleFell).
            if (tick.castleHp <= 0 && !this.castleFell) {
                this.castleFell = true
                for (let i = 0; i < 6; i++) {
                    this.time.delayedCall(i * 110, () => {
                        this.spawnImpact(
                            'bigboom',
                            this.pathEnd.x + (Math.random() * 2 - 1),
                            this.pathEnd.y + (Math.random() * 1.6 - 0.8),
                            2.6,
                        )
                    })
                }
            }
    }

    /** L’ombre reste au sol et rétrécit lorsque le chevalier s’élève. */
    private hoverKnight(x: number, ground: number, phase: number) {
        const reduced = this.reducedMotion.matches
        const time = reduced ? 0 : this.time.now + phase
        const { lift, shadow } = levitation(time, reduced)
        const g = this.enemiesGraphics
        g.fillStyle(0x231832, .56).fillEllipse(x, ground, 24*shadow, 7*shadow)
        g.fillStyle(0x351b62, .68).fillEllipse(x, ground, 15*shadow, 4*shadow)
        g.lineStyle(1.5, 0x9256eb, .88).strokeEllipse(x, ground, 29, 8)
        for (let i=0; i<6; i++) {
            const angle = time*.002 + i*Math.PI/3
            const u = x + 14*Math.cos(angle)
            const v = ground + 4*Math.sin(angle)
            const k = (time/970 + i/6)%1
            g.fillStyle(0xf6daff,.95).fillRect(Math.round(u)-1,Math.round(v),3,1)
            g.fillStyle(0xb484ff,1-k).fillRect(Math.round(u),Math.round(v-k*lift),2,3)
        }
        return lift
    }

    private drawEnemies(enemies: EnemySnapshot[], deaths: string[] = [], reachedIds: Set<string> = new Set()) {
        this.enemiesGraphics.clear()
        this.enemyBarsGraphics.clear()

        const alive = new Set(enemies.map((e) => e.id))
        const dying = new Set(deaths)
        for (const [id, sprite] of this.enemySprites) {
            if (alive.has(id)) continue
            if (dying.has(id) && sprite.anims.currentAnim?.key !== sprite.getData('dieKey')) {
                // Mort ce tick : joue l'animation de mort SUR PLACE (dernière
                // position connue), puis auto-destruction à la fin — le sprite
                // n'est plus dans les ticks suivants mais son GameObject survit
                // le temps de l'agonie.
                const dieKey = sprite.getData('dieKey') as string
                sprite.setData('dying', true)
                // Pitch selon le gabarit + léger aléa (±5%) pour éviter la répétition.
                const base = DEATH_PITCH[sprite.getData('type') as string] ?? 1
                this.playSfx('enemy_death', 55, 0.7, base * (0.95 + Math.random() * 0.1))
                sprite.play(dieKey)
                sprite.once(Phaser.Animations.Events.ANIMATION_COMPLETE, () => {
                    sprite.destroy()
                    this.enemySprites.delete(id)
                })
            } else if (reachedIds.has(id) && !sprite.getData('reached') && !sprite.getData('dying')) {
                // Atteint le château : joue une brève anim d'attaque sur place
                // (dernière position connue, devant les remparts) puis disparaît.
                // Purement cosmétique — les dégâts au château sont déjà appliqués
                // côté backend au tick d'arrivée (WaveSimulationService).
                const atkKey = `${sprite.getData('appearance')}-attack`
                sprite.setData('reached', true)
                if (this.anims.exists(atkKey)) {
                    sprite.play(atkKey)
                    this.time.delayedCall(600, () => {
                        sprite.destroy()
                        this.enemySprites.delete(id)
                    })
                } else {
                    sprite.destroy()
                    this.enemySprites.delete(id)
                }
            } else if (!dying.has(id) && !sprite.getData('dying') && !sprite.getData('reached')) {
                // Sorti du champ (fuite) sans mourir : retrait sec.
                sprite.destroy()
                this.enemySprites.delete(id)
            }
        }

        enemies.forEach((enemy) => {
            const color = ENEMY_COLORS[enemy.type] ?? 0xffffff
            const px = enemy.x * CELL_SIZE + CELL_SIZE / 2
            const py = enemy.y * CELL_SIZE + CELL_SIZE / 2
            const isBoss = enemy.type === 'BOSS_WARLORD'
            const radius = isBoss ? CELL_SIZE * 0.55 : CELL_SIZE / 3

            const actor = actors[enemy.type]
            if (actor) {
                // Rendu sprite animé : réutilise ou crée le GameObject de cet ennemi.
                let sprite = this.enemySprites.get(enemy.id)
                if (!sprite) {
                    const variant = isBoss ? bossVariant(this.activeMapId) : variantFor(enemy.type, enemy.id)
                    const key = enemyKey(enemy.type, variant)
                    sprite = this.add.sprite(px, py, `enemy-${key}`)
                    sprite.setDisplaySize(actor.display, actor.display)
                    sprite.setData('dieKey', key + '-die')
                    sprite.setData('appearance', key)
                    sprite.setData('variant', variant)
                    sprite.setData('type', enemy.type)
                    const left = mapPathDir(this.mapDef,enemy.x,enemy.y).dx < 0
                    sprite.setFlipX(left)
                    sprite.setData({ walkLeft:left, groundX:px, groundY:py, shownY:py })
                    if (enemy.type === 'DARK_KNIGHT') sprite.setData('hoverPhase', Math.random()*1760)
                    // Décaler les cycles de déplacement pour éviter une marche synchronisée.
                    sprite.play({ key: key + '-walk', randomFrame: actor.origins.length > 1 })
                    this.enemySprites.set(enemy.id, sprite)
                }
                const target = this.targets.get(enemy.id)
                const key = sprite.getData('appearance') as string
                // Terminer la frappe même quand le mur est détruit au premier coup.
                const finishing = actor.origins.length > 1 && sprite.anims.isPlaying
                    && sprite.anims.currentAnim?.key === key + '-attack'
                const wantKey = key + (target || finishing ? '-attack' : '-walk')
                if (sprite.anims.currentAnim?.key !== wantKey || !sprite.anims.isPlaying) sprite.play(wantKey)
                const stepX = px-sprite.getData('groundX')
                const stepY = py-sprite.getData('groundY')
                const walkLeft = travelLeft(stepX,sprite.getData('walkLeft'))
                sprite.setData('groundX',px)
                sprite.setData('groundY',py)
                sprite.setData('walkLeft',walkLeft)
                if (target) sprite.setData('focus',target)
                const focus:Siege|undefined = target ?? (finishing ? sprite.getData('focus') : undefined)
                const dragon = isBoss && this.activeMapId === 'desert'
                const frame = Number(sprite.anims.currentFrame?.textureFrame)-firstAttack(enemy.type)
                const pose = frame + Math.min(.99,sprite.anims.accumulator/Math.max(1,sprite.anims.nextTick))
                const aimX = focus ? (focus.tx+.5)*CELL_SIZE : px
                const aimY = focus ? (focus.ty+.5)*CELL_SIZE-5 : py
                const {left,brace} = combatStep(walkLeft,aimX-px,pose,dragon,focus?.kind==='CONTACT')
                const still = this.reducedMotion.matches
                if (left !== sprite.flipX) {
                    sprite.setData('turned',this.time.now)
                    sprite.setFlipX(left)
                }
                const since = this.time.now-(sprite.getData('turned') ?? -1000)
                const turn = still ? 0 : Math.max(0,1-since/(isBoss?155:110))
                sprite.displayWidth = actor.display*(1-.28*turn*turn)
                // Limiter le retard de l'appui à une fraction de case. Le
                // rattrapage se fait pendant le pas suivant, sans téléportation.
                let shownX=px, shownY=py
                if (!still && (brace || sprite.getData('braced'))) {
                    const vx=px-sprite.x, vy=py-sprite.getData('shownY')
                    const gap=Math.hypot(vx,vy)
                    const lag=brace ? Math.min(13,gap) : Math.max(0,gap-Math.max(.5,2.7*Math.hypot(stepX,stepY)))
                    shownX -= vx*lag/(gap||1)
                    shownY -= vy*lag/(gap||1)
                }
                sprite.setData('braced',brace || shownX!==px || shownY!==py)
                sprite.setData('shownY',shownY)
                const dy = actor.display * (actor.foot / actor.size - .5)
                const airborne = enemy.type === 'DARK_KNIGHT'
                const bossHover = isBoss && this.activeMapId === 'fourche' && !this.reducedMotion.matches
                    ? 4 + Math.sin(this.time.now / 310) * 3
                    : 0
                const lift = (airborne ? this.hoverKnight(shownX, shownY+8, sprite.getData('hoverPhase')) : 0) + bossHover
                sprite.setPosition(shownX, shownY + 8 - dy - lift)
                if (dragon && focus && frame>=3 && frame<11) {
                    poseDragon(sprite,aimX,aimY,still ? 7 : pose)
                } else if (dragon) sprite.setData('jaw',null)
                // À la reprise, montrer un pas de marche pendant la fin du
                // cycle, sans relancer l'animation ni décaler les impacts.
                if (focus?.kind==='RAY' && !still) {
                    const stride = (sprite.getData('stride') ?? 0)+Math.hypot(stepX,stepY)
                    sprite.setData('stride',stride)
                    if (frame>=(dragon?11:9) && (stepX || stepY)) {
                        sprite.setFrame(Math.floor(stride*actor.walk/(isBoss?20:14))%actor.walk)
                    }
                }
                // Tri en profondeur avec les tours (pieds ~aux 3/4 de la case) : un
                // ennemi qui passe devant une tour la recouvre, derrière il est masqué.
                sprite.setDepth(unitDepth(shownY/CELL_SIZE + 0.25))
                // Garder quatre pixels au-dessus du cadre des troupes (et au-dessus du halo de la Veilleuse).
                const barOffset = isBoss
                    ? dy + actor.display / 2 - (this.activeMapId === 'fourche' ? 6 : 13)
                    : actor.origins.length > 1 ? dy + actor.display / 2 - 6 : dy * 2 - 6
                this.drawEnemyHpBar(enemy, shownX, shownY - lift, barOffset, isBoss)
                return
            }

            this.enemiesGraphics.fillStyle(color, 1)
            if (enemy.type === 'CHARIOT') {
                // Silhouette carrée : un ENGIN, pas une créature.
                this.enemiesGraphics.fillRect(px - radius, py - radius, radius * 2, radius * 2)
            } else {
                this.enemiesGraphics.fillCircle(px, py, radius)
            }
            if (isBoss) {
                this.enemiesGraphics.lineStyle(3, 0x000000, 0.8)
                this.enemiesGraphics.strokeCircle(px, py, radius)
            } else if (enemy.type === 'DARK_KNIGHT') {
                // Liseré arcane : armure enchantée (voir EnemyType.magicArmor).
                this.enemiesGraphics.lineStyle(2, 0xa78bfa, 0.9)
                this.enemiesGraphics.strokeCircle(px, py, radius + 2)
            }

            this.drawEnemyHpBar(enemy, px, py, radius, isBoss)
        })
    }

    /** Barre de vie au-dessus d'un ennemi (commune sprites et formes géométriques). */
    private drawEnemyHpBar(enemy: EnemySnapshot, px: number, py: number, radius: number, isBoss: boolean) {
        const hpRatio = enemy.maxHp > 0 ? Math.max(0, enemy.hp / enemy.maxHp) : 0
        const barWidth = isBoss ? CELL_SIZE * 1.95 : CELL_SIZE * 0.8
        const barX = px - barWidth / 2
        const barY = Math.max(2, py - radius - 6)

        this.enemyBarsGraphics.fillStyle(0x000000, 0.5)
        this.enemyBarsGraphics.fillRect(barX, barY, barWidth, 4)
        this.enemyBarsGraphics.fillStyle(hpRatio > 0.3 ? 0x22c55e : 0xef4444, 1)
        this.enemyBarsGraphics.fillRect(barX, barY, barWidth * hpRatio, 4)
    }

    /**
     * Tir défensif du château (voir castleAttacks) : une flèche de feu part de
     * l'arrivée vers chaque ennemi touché ce tick — les archers des remparts.
     */
    private drawCastleAttacks(castleAttacks: string[], enemyById: ReadonlyMap<string, EnemySnapshot>) {
        if (castleAttacks.length === 0) return
        const castleX = this.pathEnd.x * CELL_SIZE + CELL_SIZE / 2
        const castleY = this.pathEnd.y * CELL_SIZE + CELL_SIZE / 2

        // Les archers des remparts décochent une VRAIE flèche (plus de trait) vers
        // chaque ennemi ciblé, avec le sifflement de flèche ; l'impact enflammé
        // éclate à l'arrivée. Départ un peu au-dessus du sol = les remparts.
        const fromY = castleY - CELL_SIZE * 0.6
        this.playSfx('shoot_arrow', 45, 0.8)
        castleAttacks.forEach((id) => {
            const enemy = enemyById.get(id)
            if (!enemy) return
            const ex = enemy.x * CELL_SIZE + CELL_SIZE / 2
            const ey = enemy.y * CELL_SIZE + CELL_SIZE / 2
            this.launch('castle', 1, castleX, fromY, ex, ey)
        })
    }

    /** Détruit tous les sprites d'ennemis (fin de vague / arrêt de scène). */
    private clearEnemySprites() {
        for (const sprite of this.enemySprites.values()) sprite.destroy()
        this.enemySprites.clear()
        this.targets.clear()
        this.siege?.clear()
    }

    // Anti-flood : ne rejoue un même bruitage que si `gap` ms se sont écoulés.
    private sfxLast = new Map<string, number>()
    private playSfx(name: Sfx, gap = 0, vol = 1, rate = 1) {
        const now = this.time.now
        if (gap > 0 && now - (this.sfxLast.get(name) ?? -1e9) < gap) return
        this.sfxLast.set(name, now)
        audio.play(name, { volume: vol, rate })
    }

    /** Position et diamètre en cases, orientation en degrés. */
    private spawnImpact(key: string, cellX: number, cellY: number, scale = 1, angleDeg = 0) {
        const s = IMPACT_SFX[key]
        if (s) this.playSfx(s.sfx, s.gap, s.vol ?? 1)
        this.battle.impact(key, (cellX + .5) * CELL_SIZE, (cellY + .5) * CELL_SIZE, CELL_SIZE * scale, angleDeg)
    }

    private launch(kind: string, level: number, x: number, y: number, tx: number, ty: number, radius = 0) {
        const duration = kind === 'CATAPULT' ? 210 : kind === 'BALLISTA' ? 110 : 90
        const key = kind === 'CATAPULT' ? 'explosion' : kind === 'BALLISTA' ? 'heavy' :
            'firearrow'
        const angle = Phaser.Math.RadToDeg(Math.atan2(ty-y, tx-x))
        this.battle.shot(kind, level, x, y, tx, ty, duration)
        this.time.delayedCall(duration, () => {
            this.spawnImpact(key, tx/CELL_SIZE-.5, ty/CELL_SIZE-.5, radius || .87 + level*.08, angle)
        })
    }

    /** Même grammaire de tir en solo et en multi. Seuls les événements du serveur déclenchent un tir. */
    private shoot(tower: TowerData, tx: number, ty: number, tick: number) {
        const { type, id, level = 1 } = tower
        const pose = this.poses.get(id)
        if (!pose) return
        const x = (tower.x+.5)*CELL_SIZE
        const y = (tower.y+1)*CELL_SIZE - 1 - height + (towerPose(type,level)?.pivot ?? 32)
        pose.fired = this.time.now
        pose.duration = type === 'CATAPULT' ? 480 : type === 'BALLISTA' ? 340 : 195
        this.towerWeapons.get(id)?.setRotation(Math.atan2(ty-y,tx-x) + Math.PI/2)
        if (type === 'MAGE') {
            this.battle.beam(x, y-2, tx, ty, level)
            const last = this.magicFxTick.get(id) ?? -99
            if (tick - last >= 3) {
                this.playSfx('shoot_mage', 300, .32)
                this.spawnImpact('fireball', tx/CELL_SIZE-.5, ty/CELL_SIZE-.5, .85 + level*.1)
                this.magicFxTick.set(id, tick)
            }
        } else {
            const sound = type === 'CATAPULT' ? 'shoot_catapult' : type === 'BALLISTA' ? 'shoot_bolt' : 'shoot_arrow'
            this.playSfx(sound, 50, .8)
            const diameter = type === 'CATAPULT' ? Math.max(1.2, (tower.splashRadius ?? getTowerSpec(type)?.splashRadius ?? .5) * 2) : 0
            this.launch(type, level, x, y, tx, ty, diameter)
        }
    }

    /**
     * Voile gris sur chaque tour étourdie par le pulse d'un Boss (voir
     * TickSnapshot.stunnedTowers) : la tour est réduite au silence tant que le
     * voile est visible — le joueur doit comprendre d'un coup d'œil pourquoi
     * elle ne tire plus, sinon l'étourdissement passe pour un bug de tir.
     */
    private drawStunnedTowers(stunnedTowers: string[]) {
        stunnedTowers.forEach((towerId) => {
            const tower = this.towersById.get(towerId)
            if (!tower) return

            const px = tower.x * CELL_SIZE
            const py = tower.y * CELL_SIZE

            this.effectsGraphics.fillStyle(0x64748b, 0.55) // slate-500, voile semi-opaque
            this.effectsGraphics.fillRect(px, py, CELL_SIZE, CELL_SIZE)
            this.effectsGraphics.lineStyle(2, 0x94a3b8, 0.9) // slate-400
            this.effectsGraphics.strokeRect(px + 2, py + 2, CELL_SIZE - 4, CELL_SIZE - 4)
        })
    }

    private playSieges(hits: Siege[]) {
        const previous = this.targets
        this.targets = new Map()
        for (const hit of hits) {
            if (hit.kind === 'BURST' || hit.kind === 'AURA') continue
            if (hit.kind === 'RAY' || !this.targets.has(hit.enemyId)) this.targets.set(hit.enemyId,hit)
            if (previous.get(hit.enemyId)?.kind === hit.kind) continue
            if (hit.type === 'CHARIOT') this.playSfx('shoot_frost',240,.55)
            else if (hit.type === 'TROLL') this.playSfx('catapult_impact',200,.55,.72)
            else if (hit.kind === 'CONTACT') this.playSfx('impact_hit',160,.4)
        }
        this.siege.accept(hits)
    }

    private drawEffects(
        damageEvents: DamageEvent[],
        enemyById: ReadonlyMap<string, EnemySnapshot>,
        tickIndex: number,
    ) {
        // Le serveur renvoie un dégât par victime. Un seul rocher par tir de zone.
        const fired = new Set<string>()
        for (const event of damageEvents) {
            const tower = this.towersById.get(event.towerId)
            const enemy = enemyById.get(event.enemyId)
            if (!tower || !enemy || fired.has(tower.id)) continue
            fired.add(tower.id)
            this.shoot(tower, (enemy.x+.5)*CELL_SIZE, (enemy.y+.5)*CELL_SIZE, tickIndex)
        }
    }

    // ── Terrain (sol + route serpentine + props) ─────────────────────────

    /** Effet d'ambiance selon le biome : neige qui tombe (snow) ou soleil tapant (desert). */
    private initWeather() {
        const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
        if (this.mapDef.biome === 'spring' || this.mapDef.biome === 'autumn') {
            const color = this.mapDef.biome === 'spring' ? 0xffc7cf : 0xff9d40
            for (let i=0; i<36; i++) this.addWeatherGrain(54, w, h, 9 + Math.random()*17,
                8 + Math.random()*11, 1 + Math.random(), .65, color)
        } else if (this.mapDef.biome === 'snow') {
            // Flocons : une couche au-dessus du jeu, animée chaque frame (updateWeather).
            this.snowflakes = []
            for (let i = 0; i < 90; i++) {
                this.addWeatherGrain(60, w, h, 12 + Math.random() * 22, -6 + Math.random() * 12,
                    1 + Math.random() * 2.2, 0.35 + Math.random() * 0.5, 0xffffff)
            }
        } else if (this.mapDef.biome === 'desert') {
            // Soleil TAPANT. 1) Halo chaud vif au coin haut-droit (soleil), alpha qui
            // respire. 2) Rayons de soleil (god rays) qui balaient et pulsent. Placés
            // au-dessus du sol mais sous les unités (depth < 0) → ambiance sans gêner.
            const sunX = w * 0.85, sunY = h * 0.05
            const key = 'sun-glare'
            {
                const tex = this.textures.get(key) instanceof Phaser.Textures.CanvasTexture
                    ? this.textures.get(key) as Phaser.Textures.CanvasTexture
                    : this.textures.createCanvas(key, w, h)
                const ctx = tex?.getContext()
                if (ctx) {
                    const g = ctx.createRadialGradient(sunX, sunY, 0, sunX, sunY, Math.max(w, h) * 0.95)
                    g.addColorStop(0, 'rgba(255,244,190,0.70)')
                    g.addColorStop(0.18, 'rgba(255,212,120,0.32)')
                    g.addColorStop(1, 'rgba(255,170,80,0)')
                    ctx.fillStyle = g
                    ctx.fillRect(0, 0, w, h)
                    tex?.refresh()
                }
            }
            const sun = this.add.image(0, 0, key).setOrigin(0, 0).setDepth(-8).setAlpha(0.55)
            this.tweens.add({ targets: sun, alpha: { from: 0.45, to: 0.8 }, duration: 4200, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' })

            // Sable soufflé : grains sable qui dérivent en biais (surtout latéral), épars
            // et translucides → vivant et lisible, sans masquer le jeu (même système que
            // la neige, voir updateWeather). Couche au-dessus du plateau.
            this.snowflakes = []
            for (let i = 0; i < 70; i++) {
                this.addWeatherGrain(55, w, h, 5 + Math.random() * 11, 40 + Math.random() * 52,
                    0.9 + Math.random() * 1.7, 0.24 + Math.random() * 0.32,
                    Math.random() < 0.5 ? 0xe7d7ac : 0xdcc790)
            }
            // Mirage : lignes chaudes ondulantes au ras du sol, animées (updateWeather).
            // Sous les unités (depth -6) → shimmer sur le sable sans masquer le jeu.
            // Une onde est dessinée UNE fois dans une petite texture, puis chaque
            // ligne la tuile sur la largeur et la fait défiler (au lieu de 10
            // polylignes de 80 points re-tracées à chaque frame).
            if (!this.textures.exists('fx-heat')) {
                const tex = this.textures.createCanvas('fx-heat', HEAT_WAVELENGTH, 12)
                const ctx = tex?.getContext()
                if (ctx) {
                    ctx.strokeStyle = '#fff2d0'
                    ctx.lineWidth = 2
                    ctx.beginPath()
                    for (let x = 0; x <= HEAT_WAVELENGTH; x += 2) {
                        const y = 6 + Math.sin((x / HEAT_WAVELENGTH) * Math.PI * 2) * HEAT_TEX_AMP
                        if (x === 0) ctx.moveTo(x, y)
                        else ctx.lineTo(x, y)
                    }
                    ctx.stroke()
                    tex?.refresh()
                }
            }
            this.heatLines = []
            const lines = 10
            for (let i = 0; i < lines; i++) {
                const y = h * 0.40 + (h * 0.55) * (i / (lines - 1))
                const amp = 2 + 1.6 * (i / lines)
                const line = this.add.tileSprite(0, y, w, 12, 'fx-heat').setOrigin(0, 0.5).setDepth(-6)
                line.setScale(1, amp / HEAT_TEX_AMP)
                this.heatLines.push(line)
            }
        }
    }

    /** Un grain d'ambiance (flocon / sable) : petite Image ronde teintée. */
    private addWeatherGrain(depth: number, w: number, h: number, vy: number, vx: number, r: number, alpha: number, color: number) {
        if (!this.textures.exists('fx-dot')) {
            const tex = this.textures.createCanvas('fx-dot', 8, 8)
            const ctx = tex?.getContext()
            if (ctx) {
                ctx.fillStyle = '#ffffff'
                ctx.beginPath()
                ctx.arc(4, 4, 4, 0, Math.PI * 2)
                ctx.fill()
                tex?.refresh()
            }
        }
        const x = Math.random() * w, y = Math.random() * h
        const img = this.add.image(x, y, 'fx-dot').setDepth(depth).setAlpha(alpha).setTint(color).setScale(r / 4)
        this.snowflakes.push({ img, x, y, vy, vx })
    }

    /** Décor seul en parallaxe. Les repères des cases et les portées restent fixes. */
    private updateWeather(delta: number) {
        const reduced = this.reducedMotion.matches
        const lag = 1 - Math.exp(-Math.min(delta, 80)/190)
        const wind = this.wind
        wind.x = reduced ? 0 : wind.x+(wind.tx-wind.x)*lag
        wind.y = reduced ? 0 : wind.y+(wind.ty-wind.y)*lag
        const clock = this.time.now*.0015
        for (const {image,phase} of this.animatedScenery) {
            const frame = reduced ? 0 : (Math.floor(this.time.now/130)+phase) % SCENERY_FRAMES
            if (Number(image.frame.name) !== frame) image.setFrame(frame)
        }
        const fort = this.stronghold
        if (fort) {
            // Le donjon déborde sur la grille. Dégager l’aperçu derrière les toits.
            const cell = this.hoverCell
            const behind = cell && Math.abs((cell.x + .5)*CELL_SIZE - fort.x) < (fort.displayWidth + CELL_SIZE)/2
                && cell.y*CELL_SIZE < fort.y && (cell.y+1)*CELL_SIZE > fort.y - fort.displayHeight
                && mapIsBuildable(this.mapDef, cell.x, cell.y)
            const opacity = behind ? .25 : 1
            if (fort.alpha !== opacity) fort.setAlpha(opacity)
            const frame = this.wear * DUCHY_FRAMES + (reduced ? 0 : Math.floor(this.time.now / 100) % DUCHY_FRAMES)
            if (Number(fort.frame.name) !== frame) fort.setFrame(frame)
            if (!reduced && this.time.now < this.hitUntil) fort.setTint(0xff9982)
            else if (fort.isTinted) fort.clearTint()
        }
        for (const layer of this.layers) {
            const breeze = reduced ? 0 : Math.sin(clock+layer.x*.03+layer.y*.015)
            const dx = (wind.x + breeze*.42)*layer.drift
            layer.image.setPosition(layer.x+Math.round(dx), layer.y+Math.round(wind.y*layer.drift*.56))
        }
        if (reduced) return
        const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
        const dt = Math.min(delta, 50) / 1000 // borné (onglet en arrière-plan)
        for (const f of this.snowflakes) {
            f.y += f.vy * dt
            f.x += f.vx * dt + Math.sin(f.y * 0.03) * 0.4
            if (f.y > h + 4) { f.y = -4; f.x = Math.random() * w }
            if (f.x < -6) f.x = w + 6
            else if (f.x > w + 6) f.x = -6
            f.img.setPosition(f.x + wind.x*9, f.y + wind.y*6)
        }

        // Mirage / ondes de chaleur (desert) : chaque ligne fait défiler son onde
        // (même déphasage par ligne qu'avant) et respire en opacité.
        if (this.heatLines.length > 0) {
            this.heatPhase += Math.min(delta, 50) * 0.004
            const k = (Math.PI * 2) / HEAT_WAVELENGTH
            this.heatLines.forEach((line, i) => {
                line.tilePositionX = (this.heatPhase * 3 + i) / k
                line.setAlpha(0.05 + 0.06 * (0.5 + 0.5 * Math.sin(this.heatPhase * 1.6 + i * 0.7)))
            })
        }
    }

    /** Une planche par motif animé, réutilisée par les lanternes et les maisons. */
    private addScenery(prop: Scenery) {
        const {x,y,kind} = prop
        const w = prop.w*2, h = prop.h*2
        const key = 'scenery-' + kind
        if (!this.textures.exists(key)) {
            const tex = this.textures.createCanvas(key, w * SCENERY_FRAMES, h)
            if (!tex) return
            const ctx = tex.getContext()
            for (let frame = 0; frame < SCENERY_FRAMES; frame++) {
                ctx.save()
                ctx.translate(frame*w,0)
                paintScenery(ctx,prop,frame)
                ctx.restore()
                tex.add(frame,0,frame*w,0,w,h)
            }
            tex.refresh()
        }
        const image = this.add.image(x*2,y*2,key,0).setOrigin(0).setDepth(-13)
        image.setFlipX(prop.flip)
        this.animatedScenery.push({ image, phase: (x*7+y*3)%SCENERY_FRAMES })
    }

    private drawTerrain() {
        const key = 'landscape-' + this.activeMapId
        const tex = this.textures.createCanvas(key, GRID_WIDTH*40, GRID_HEIGHT*40)
        if (!tex) return
        paintLandscape(tex.getContext(), this.mapDef, (x, y, kind, seed) => {
            const name = key + '-crown-' + seed%12
            if (!this.textures.exists(name)) {
                const tree = this.textures.createCanvas(name, 32, 36)
                if (!tree) return
                paintCanopy(tree.getContext(), kind, seed)
                tree.refresh()
            }
            const image = this.add.image(x*2, y*2-68, name).setScale(2).setOrigin(.5,0).setDepth(-14)
            this.layers.push({ image, x: image.x, y: image.y, drift: 1.5 + y/210 })
        }, prop => this.addScenery(prop))
        tex.refresh()
        this.add.image(0,0,key).setOrigin(0).setDepth(-20)
        this.addVignette()
    }

    /** Vignette : assombrit les bords du champ pour l'ambiance (texture canvas radiale,
     *  générée une seule fois). Depth -10 : au-dessus du décor, sous les tours/ennemis. */
    private addVignette() {
        const w = GRID_WIDTH * CELL_SIZE, h = GRID_HEIGHT * CELL_SIZE
        if (!this.textures.exists('vignette')) {
            const tex = this.textures.createCanvas('vignette', w, h)
            const ctx = tex?.getContext()
            if (ctx) {
                const g = ctx.createRadialGradient(w / 2, h / 2, Math.min(w, h) * 0.35, w / 2, h / 2, Math.max(w, h) * 0.62)
                g.addColorStop(0, 'rgba(0,0,0,0)')
                g.addColorStop(1, 'rgba(10,6,2,0.5)')
                ctx.fillStyle = g
                ctx.fillRect(0, 0, w, h)
                tex?.refresh()
            }
        }
        this.add.image(0, 0, 'vignette').setOrigin(0, 0).setDepth(-10)
    }

    // ── Dessin de la grille ──────────────────────────────────────────────

    /**
     * Fige un calque Graphics STATIQUE en texture, affichée comme une simple Image.
     * En WebGL, Phaser re-tessellise un Graphics à CHAQUE image, même inchangé :
     * le quadrillage des parcelles (~200 rectangles arrondis, 12 000 commandes)
     * coûtait à lui seul ~78 % du temps d'une image au banc de charge. Une Image
     * ne coûte qu'un quad.
     */
    private bakeStatic(g: Phaser.GameObjects.Graphics, key: string, depth: number) {
        if (this.textures.exists(key)) this.textures.remove(key)
        g.generateTexture(key, GRID_WIDTH * CELL_SIZE, GRID_HEIGHT * CELL_SIZE)
        g.destroy()
        return this.add.image(0, 0, key).setOrigin(0, 0).setDepth(depth)
    }

    private drawGrid() {
        // On ne quadrille PLUS tout : on marque seulement les cases
        // CONSTRUCTIBLES (hors couloir) d'un liseré clair façon "parcelle" — ça
        // montre où poser des tours et c'est plus joli qu'une grille pleine. Le
        // couloir (route) reste net. Dessiné une fois puis figé (voir bakeStatic).
        const plots = this.make.graphics({}, false)
        for (let x = 0; x < GRID_WIDTH; x++) {
            for (let y = 0; y < GRID_HEIGHT; y++) {
                // Parcelle affichée UNIQUEMENT sur les cases constructibles (bande au
                // bord des routes). Les zones mortes (loin des routes) restent nues —
                // elles accueilleront le décor. Rangée du haut = tampon réservé.
                if (!mapIsBuildable(this.mapDef, x, y) || y < TOP_RESERVED_ROWS) continue
                const px = x * CELL_SIZE
                const py = y * CELL_SIZE
                const winter = this.mapDef.biome === 'snow'
                plots.fillStyle(winter ? 0x263e60 : 0x1d1923, winter ? .21 : .12)
                plots.fillRect(px+3, py+3, 34, 34)
                plots.lineStyle(1, 0xffedb5, .28).strokeRect(px+3.5, py+3.5, 33, 33)
                for (const a of [-1,1]) for (const b of [-1,1]) {
                    const x0=px+20+a*16, y0=py+20+b*16
                    plots.fillStyle(0xffedbd, .54)
                    plots.fillRect(x0-(a>0?4:1),y0-1,5,2)
                    plots.fillRect(x0-1,y0-(b>0?4:1),2,5)
                }
            }
        }
        // Juste sous les calques de jeu (depth 0), au-dessus du terrain et de la vignette.
        this.bakeStatic(plots, 'build-plots', -1)
    }

    private drawPath() {
        // Textures natives réutilisables : même silhouette lisible, matériaux par saison.
        const portalKey = () => {
            const key = `fort-${this.activeMapId}-enemy`
            if (!this.textures.exists(key)) {
                const frames = PORTAL_FRAMES
                const columns = 8
                const tex = this.textures.createCanvas(key, FORT_WIDTH * columns, FORT_HEIGHT * Math.ceil(frames / columns))
                if (tex) {
                    const ctx = tex.getContext()
                    for (let frame = 0; frame < frames; frame++) {
                        const fx = (frame % columns) * FORT_WIDTH, fy = Math.floor(frame / columns) * FORT_HEIGHT
                        ctx.save(); ctx.translate(fx, fy)
                        paintPortal(ctx, this.activeMapId, frame / frames)
                        ctx.restore()
                        tex.add(frame, 0, fx, fy, FORT_WIDTH, FORT_HEIGHT)
                    }
                    tex.refresh()
                }
            }
            if (!this.anims.exists(key)) {
                this.anims.create({ key, frames: this.anims.generateFrameNumbers(key, { start: 0, end: PORTAL_FRAMES - 1 }), frameRate: 16, repeat: -1 })
            }
            return key
        }
        const uniqueStarts = mapLaneStarts(this.mapDef).filter(
            (s, i, arr) => arr.findIndex(o => o.x === s.x && o.y === s.y) === i,
        )
        for (const start of uniqueStarts) {
            const key = portalKey()
            this.add.sprite(Math.min(756, Math.max(44, start.x * CELL_SIZE + 20)), start.y * CELL_SIZE + 37, key, 0)
                .setOrigin(0.5, 1).setDisplaySize(88, 108).setDepth(unitDepth(start.y + 0.9)).play(key)
        }
        const end = mapCastle(this.mapDef)
        const castleWidth = this.activeMapId === 'fourche' ? 104 : 120
        const castleHeight = this.activeMapId === 'fourche' ? 127 : 147
        const halfCastle = castleWidth / 2
        // Automne et désert : château descendu d'une case, il masquait des emplacements de tours
        // au-dessus de la fin de la route (purement visuel, la route ne change pas).
        const drop = this.activeMapId === 'autumn' || this.activeMapId === 'desert' ? 1 : 0
        this.stronghold = this.add.image(Phaser.Math.Clamp(end.x * CELL_SIZE + 20, halfCastle, GRID_WIDTH * CELL_SIZE - halfCastle), (end.y + drop) * CELL_SIZE + 37, 'duchy-' + this.activeMapId, this.wear * DUCHY_FRAMES)
            .setOrigin(0.5, 1).setDisplaySize(castleWidth, castleHeight).setDepth(DEPTH_UNITS - .01)
        if (this.activeMapId === 'autumn') {
            // Brume d'ambiance seulement : discrète, sans effet de portée.
            const mistKey = 'castle-autumn-mist'
            if (!this.textures.exists(mistKey)) {
                const texture = this.textures.createCanvas(mistKey, 96, 24)
                if (texture) {
                    const ctx = texture.getContext()
                    for (let layer = 0; layer < 4; layer++) {
                        ctx.fillStyle = `rgba(211, 207, 225, ${0.025 + layer * 0.012})`
                        ctx.beginPath()
                        ctx.ellipse(48, 13, 46 - layer * 7, 10 - layer * 2, 0, 0, Math.PI * 2)
                        ctx.fill()
                    }
                    texture.refresh()
                }
            }
            for (let i = 0; i < 3; i++) {
                const mist = this.add.image(709 + i * 24, (end.y + drop) * CELL_SIZE + 23 + i * 9, mistKey)
                    .setScale(0.65 + i * 0.12).setAlpha(0.6).setDepth(unitDepth(end.y + drop + 1.1))
                this.layers.push({ image: mist, x: mist.x, y: mist.y, drift: 6 + i*3 })
            }
        }
    }
}
