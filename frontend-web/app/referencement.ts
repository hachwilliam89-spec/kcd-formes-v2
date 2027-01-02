export const SITE = 'https://kcd-formes.fr'
export const affiche = '/opengraph-image.jpg?v=3'
export const titre = 'War Seasons – Tower defense gratuit en ligne'
export const description = 'Défends ton château dans quatre duchés au fil des saisons. Joue en solo, en coop ou en duel sur navigateur. Essaie le solo gratuitement sans compte.'
export const presentation = 'War Seasons est un tower defense en ligne. Place tes tours avant la crue du printemps, adapte ta défense à la brume d’automne et affronte le Gardien à la vague 10.'
export const jeu = {
    '@context': 'https://schema.org',
    '@type': 'VideoGame',
    '@id': SITE + '/#jeu',
    name: 'War Seasons',
    url: SITE + '/',
    image: SITE + affiche,
    description,
    genre: 'Tower defense',
    inLanguage: 'fr',
    gamePlatform: 'Navigateur web',
    isAccessibleForFree: true,
    playMode: ['https://schema.org/SinglePlayer', 'https://schema.org/MultiPlayer', 'https://schema.org/CoOp'],
}
