// Contenu et persistance du tutoriel contextuel (bulles BD).
// - Ennemis : conseil affiché à la 1re apparition de chaque type pendant une vague.
// - Tours : conseil affiché à la 1re sélection de chaque type.
// - Astuces : fonctionnalités d'interface, chacune au moment où elle sert.
// Persistance : localStorage, clé par pseudo (= "par compte" sur ce navigateur).
// Le joueur peut couper toutes les bulles (setTutorialEnabled) et les revoir
// depuis le début (resetTutorial).

export type TutorialEntry = {
  title: string
  body: string
  icon?: string // chemin d'icône pixel optionnel (public/sprites/ui)
}

import { bossVariant } from './boss'
import { getSeasonalRules, percentOff, floodWavesLabel } from '@/store/catalogStore'

// Effets chiffrés des saisons : lus au moment d'afficher la bulle (catalogue serveur chargé).
const fertile = () => percentOff(getSeasonalRules().fertileGoldFactor)
const hail = () => percentOff(getSeasonalRules().hailDamageFactor)
const fogShield = () => percentOff(getSeasonalRules().fogDamageTakenFactor)
const fogRange = () => getSeasonalRules().fogRangePenalty

export type TutorialKind = 'enemy' | 'tower' | 'tip'

// clé = type d'ennemi (voir EnemyType backend / SPRITE_ENEMY_TYPES).
export const ENEMY_TUTORIAL: Record<string, TutorialEntry> = {
  GOBLIN: {
    title: 'Gobelin',
    body: "Piétaille rapide et fragile. Peu de PV : n'importe quelle tour l'abat. Le vrai danger, c'est le nombre — prévois du dégât de zone.",
  },
  ORC: {
    title: 'Orc',
    body: 'Plus résistant que le gobelin et avance en groupe. Rien de spécial, mais il encaisse : concentre le feu pour ne pas te faire déborder.',
  },
  TROLL: {
    title: 'Troll de roche',
    body: 'Il frappe le sol. Des pics de roche jaillissent un à un jusqu’au pied de ta tour. Une baliste perce sa cuirasse.',
  },
  SAPEUR: {
    title: 'Sapeur',
    body: "Il ne vise PAS le château : il s'en prend à tes TOURS et les détruit. Barre-lui la route avec des murs et garde des tours de rechange.",
  },
  CHARIOT: {
    title: 'Troll des glaces',
    body: "Il lance trois cristaux de glace en cloche. Il avance en visant la tour la plus proche. Abats-le avant qu’il ne longe tes défenses.",
  },
  DARK_KNIGHT: {
    title: 'Chevalier noir',
    body: "Quelle que soit son arme, repère le cercle violet sous ses pieds. Les tirs physiques ricochent sur son armure. Place un Mage près du chemin, lui seul peut le blesser.",
  },
  BOSS_WARLORD: {
    title: 'Seigneur écarlate',
    body: 'Sa hache projette une lame de feuilles sur la tour la plus proche.',
  },
}

const guardians = [
    {title:'Titan des Racines',body:'Quand son poing frappe le sol, les racines remontent jusqu’à la tour la plus proche.'},
    {title:'Dragon solaire',body:'Il renverse la tête avant de concentrer son souffle sur la tour la plus proche.'},
    ENEMY_TUTORIAL.BOSS_WARLORD,
    {title:'Veilleuse des glaces',body:'Ses lanternes marquent la tour la plus proche. Une lance de glace s’abat sur le flocon.'},
]
export function enemyEntry(type:string, mapId?:string): TutorialEntry {
    if(type !== 'BOSS_WARLORD')return ENEMY_TUTORIAL[type]
    const entry=guardians[bossVariant(mapId)]
    return {...entry,body:entry.body+' Son onde étourdit les tours proches. L’aura verte soigne son escorte.'}
}

// clé = type de tour (voir TowerType backend).
export const TOWER_TUTORIAL: Record<string, TutorialEntry> = {
  ARCHER: {
    title: 'Archer',
    body: 'Tour de base, bon marché et à cadence rapide. Polyvalente contre la piétaille. Dégâts modestes par tir : la quantité fait la force.',
  },
  MAGE: {
    title: 'Mage',
    body: 'Rayon magique continu. SEULE tour capable de blesser le Chevalier noir. Portée courte : colle-la au chemin pour un maximum de temps de tir.',
  },
  CATAPULT: {
    title: 'Catapulte',
    body: "Dégâts de ZONE : un tir touche tous les ennemis autour de l'impact. Lente mais dévastatrice sur les groupes serrés.",
  },
  BALLISTA: {
    title: 'Baliste',
    body: 'Perce-blindage : dégâts doublés contre les grosses cibles (Troll, Troll des glaces, Chevalier noir, Boss). Chère et lente — ton arme anti-élite.',
  },
  WALL: {
    title: 'Mur-barrage',
    body: "Seule structure posée SUR le chemin : les ennemis doivent la détruire pour passer. Crée des bouchons sous tes tours. Max 6 murs.",
  },
}

// Astuces d'interface — clé = moment de déclenchement (voir game/page.tsx).
export const FEATURE_TUTORIAL: Record<string, TutorialEntry> = {
  // À l'arrivée sur le plateau.
  build: {
    title: 'Construire',
    body: "Choisis une défense, puis désigne une case sur le terrain. Le cercle indique la portée de la tour. Au clavier, utilise les touches 1 à 5 pour choisir et Échap pour annuler.",
  },
  // Après la 1re tour posée.
  inspect: {
    title: 'Tes tours',
    body: 'Survole une tour pour voir sa portée. Clique-la pour la sélectionner : coins dorés sur le plateau, et sa fiche dans le panneau pour l’améliorer ou choisir sa cible.',
  },
  // À la 1re sélection d'une tour.
  upgrade: {
    title: 'Améliorer et cibler',
    body: 'Chaque niveau (3 max) augmente dégâts, portée et solidité. La priorité de tir choisit l’ennemi visé : le plus proche, le plus avancé ou le plus solide. Échap ferme la fiche.',
  },
  // Cartes saisonnières : à l'arrivée sur la carte, puis à la 1re annonce de chaque
  // phénomène. Pas de bandeau permanent : le joueur attentif lit le plateau.
  spring: {
    title: 'Les Jardins éveillés',
    get body() { return `Le château est au cœur du lac : tous les ennemis finissent sur ses deux ponts. Terre fertile : chaque ennemi tué rapporte +${fertile()} % d’or. Les berges (roseaux, vaguelette) se construisent mais sont inondables : aux vagues ${floodWavesLabel()}, la crue en noie une partie : leurs tours ne tirent plus pendant la vague, mais aucun ennemi ne peut les atteindre. Le côté noyé change à chaque crue.` },
  },
  flood: {
    title: 'Crue annoncée',
    body: 'La bruine annonce la crue : les berges qui clignotent seront sous l’eau à la prochaine vague : leurs tours ne tireront pas, mais Sapeurs, rayons et boss ne pourront pas les toucher. Ne compte pas sur elles pour tirer cette fois-ci.',
  },
  // Printemps, fin de la 1re vague : d'où vient l'or en plus.
  fertile: {
    title: 'Terre fertile',
    get body() { return `Le printemps est généreux : chaque ennemi tué ici rapporte +${fertile()} % d’or. De quoi reconstruire après une crue — et poser des tours hors des berges inondables.` },
  },
  hail: {
    title: 'Grêle annoncée',
    get body() { return `Des grêlons tombent : la prochaine vague sera grêlée. Armures cabossées, les ennemis subiront +${hail()} % de dégâts. C’est le moment d’être agressif.` },
  },
  // Automne : la 1re fois qu'une tour se retrouve sous la brume annoncée.
  fogShield: {
    title: 'Brume protectrice',
    get body() { return `Une de tes tours sera dans la brume à la prochaine vague : elle perd ${fogRange()} case de portée, mais l’ennemi la voit mal. Sapeurs, rayons et ondes du boss lui feront ${fogShield()} % de dégâts en moins (pas aux murs). Bonne place pour une tour exposée.` },
  },
  autumn: {
    title: 'Le Val des feuilles',
    get body() { return `Un raccourci coupe le serpentin. La boue brune ralentit les ennemis (pas les Trolls ni les boss) : couvre-la bien. La brume blanche coûte ${fogRange()} case de portée aux tours qu’elle recouvre, mais les cache : elles encaissent ${fogShield()} % de dégâts en moins (Sapeurs, rayons, boss). Les deux changent de place à chaque vague — une averse annonce le changement : regarde le plateau avant de lancer la vague.` },
  },
  // À la fin de la 1re vague.
  combat: {
    title: 'Pendant les vagues',
    body: 'Tu peux cliquer une tour en plein combat pour suivre ses PV et sa portée. Construction, amélioration et ciblage attendent la fin de la vague.',
  },
}

const storageKey = (username: string) => `kcd_tuto_seen_${username || 'invite'}`
const disabledKey = (username: string) => `kcd_tuto_off_${username || 'invite'}`

/** Bulles de conseils actives pour ce compte (activées par défaut). */
export function isTutorialEnabled(username: string): boolean {
  if (typeof window === 'undefined') return true
  try {
    return window.localStorage.getItem(disabledKey(username)) !== '1'
  } catch {
    return true
  }
}

/** Active / coupe toutes les bulles (ennemis, tours, astuces) pour ce compte. */
export function setTutorialEnabled(username: string, enabled: boolean) {
  if (typeof window === 'undefined') return
  try {
    if (enabled) window.localStorage.removeItem(disabledKey(username))
    else window.localStorage.setItem(disabledKey(username), '1')
  } catch {
    /* quota / mode privé : le réglage ne survivra simplement pas au rechargement */
  }
}

/** Ensemble des clés de tuto déjà vues par ce compte (sur ce navigateur). */
export function getSeenTutorials(username: string): Set<string> {
  if (typeof window === 'undefined') return new Set()
  try {
    const raw = window.localStorage.getItem(storageKey(username))
    return new Set(raw ? (JSON.parse(raw) as string[]) : [])
  } catch {
    return new Set()
  }
}

/** Marque une clé comme vue (persisté). */
export function markTutorialSeen(username: string, key: string) {
  if (typeof window === 'undefined') return
  const seen = getSeenTutorials(username)
  seen.add(key)
  try {
    window.localStorage.setItem(storageKey(username), JSON.stringify([...seen]))
  } catch {
    /* quota / mode privé : on ignore, le tuto se réaffichera simplement */
  }
}

/** Réinitialise le tuto pour ce compte (bouton "Revoir le tuto"). */
export function resetTutorial(username: string) {
  if (typeof window === 'undefined') return
  try {
    window.localStorage.removeItem(storageKey(username))
  } catch {
    /* ignore */
  }
}
