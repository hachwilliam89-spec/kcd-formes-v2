import type { TowerType } from '@/store/catalogStore'

// Présentation propre au web. Coûts, déblocages, stats par niveau, règle de pose
// et limite de murs viennent du catalogue du serveur (store/catalogStore.ts).
const TOWER_LABEL: Record<TowerType, string> = {
    ARCHER: 'Archer',
    MAGE: 'Mage',
    CATAPULT: 'Catapulte',
    BALLISTA: 'Baliste',
    WALL: 'Mur',
}
export const towerLabel = (type: TowerType) => TOWER_LABEL[type] ?? type

// Rôle de chaque tour (panneau d'évolution) : phrase courte de présentation.
export const TOWER_ROLE: Record<TowerType, string> = {
    ARCHER: 'Tir rapide monocible, polyvalent.',
    MAGE: 'Dégâts magiques, ignore l’armure.',
    CATAPULT: 'Dégâts de zone sur les groupes.',
    BALLISTA: 'Longue portée, priorise les grosses cibles.',
    WALL: 'Bloque les ennemis sur la route.',
}

export const towerNames: Record<string, string[]> = {
    WALL: ['Palissade'],
    ARCHER: ['Tour de guet', 'Bastion des archers', 'Donjon royal'],
    MAGE: ['Sanctuaire', 'Flèche de cristal', 'Observatoire astral'],
    CATAPULT: ['Lance-pierres', 'Mangonneau', 'Trébuchet solaire'],
    BALLISTA: ['Arbalète de siège', 'Baliste blindée', 'Crocs du dragon'],
}
