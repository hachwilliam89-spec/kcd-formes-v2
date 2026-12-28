import { describe, expect, it, vi } from 'vitest'
import { ENEMY_TUTORIAL, enemyEntry, getSeenTutorials, isTutorialEnabled, markTutorialSeen, resetTutorial, setTutorialEnabled } from './tutorial'

describe('mémoire des conseils', () => {
    it('retient les conseils vus, séparément pour chaque compte', () => {
        markTutorialSeen('kim', 'enemy:ORC')
        markTutorialSeen('kim', 'tower:MAGE')
        expect(getSeenTutorials('kim')).toEqual(new Set(['enemy:ORC', 'tower:MAGE']))
        expect(getSeenTutorials('alex')).toEqual(new Set())
    })

    it('« revoir le tuto » oublie les conseils vus', () => {
        markTutorialSeen('kim', 'enemy:ORC')
        resetTutorial('kim')
        expect(getSeenTutorials('kim')).toEqual(new Set())
    })

    it('se coupe et se réactive pour un seul compte', () => {
        expect(isTutorialEnabled('kim')).toBe(true)
        setTutorialEnabled('kim', false)
        expect(isTutorialEnabled('kim')).toBe(false)
        expect(isTutorialEnabled('alex')).toBe(true)
        setTutorialEnabled('kim', true)
        expect(isTutorialEnabled('kim')).toBe(true)
    })

    it('repart de zéro si la sauvegarde est illisible', () => {
        localStorage.setItem('kcd_tuto_seen_kim', '{pas du json')
        expect(getSeenTutorials('kim')).toEqual(new Set())
    })

    it('laisse jouer quand le navigateur refuse d’enregistrer', () => {
        vi.spyOn(Storage.prototype, 'setItem').mockImplementation(() => { throw new Error('quota') })
        expect(() => markTutorialSeen('kim', 'enemy:ORC')).not.toThrow()
        expect(() => setTutorialEnabled('kim', false)).not.toThrow()
    })
})

describe('gardiens saisonniers', () => {
    it('adapte le nom et la description du boss à la carte sans changer les troupes', () => {
        const titles = ['spring', 'desert', 'autumn', 'fourche'].map((mapId) => enemyEntry('BOSS_WARLORD', mapId).title)
        expect(titles).toEqual([
            'Titan des Racines',
            'Dragon solaire',
            'Seigneur écarlate',
            'Veilleuse des glaces',
        ])
        expect(enemyEntry('BOSS_WARLORD', 'spring').body).toContain('racines')
        expect(enemyEntry('ORC', 'spring')).toBe(ENEMY_TUTORIAL.ORC)
    })
})
