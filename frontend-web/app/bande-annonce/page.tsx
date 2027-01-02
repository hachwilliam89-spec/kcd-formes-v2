import type { Metadata } from 'next'
import { SITE, affiche, jeu, presentation } from '../referencement'

const titre = 'War Seasons – Bande-annonce et quatre duchés à défendre'
const description = 'Découvre les combats de War Seasons en pixel art en 2.5D, du printemps de Valfleur aux glaces de Nordheim. Lance ensuite une partie gratuite dans ton navigateur.'
const url = SITE + '/bande-annonce'
const video = {
    '@context': 'https://schema.org',
    '@type': 'VideoObject',
    name: titre,
    description,
    inLanguage: 'fr',
    thumbnailUrl: jeu.image,
    contentUrl: 'https://www.wkhach.dev/videos/war-seasons-trailer.mp4',
    uploadDate: '2027-01-02T17:41:58+01:00',
    duration: 'PT46S',
    about: { '@type': 'VideoGame', '@id': jeu['@id'], name: jeu.name, url: jeu.url },
}

export const metadata: Metadata = {
    title: titre,
    description,
    alternates: { canonical: url },
    openGraph: {
        type: 'video.other', locale: 'fr_FR', siteName: jeu.name, title: titre, description, url,
        images: [{ url: video.thumbnailUrl, width: 1920, height: 1080, alt: 'War Seasons et le château flottant des quatre duchés' }],
    },
    twitter: { card: 'summary_large_image', title: titre, description, images: [video.thumbnailUrl] },
}

export default function BandeAnnonce() {
    return (
        <main className="min-h-dvh bg-linear-to-b from-[#241930] to-[#0b1021] px-5 py-7 text-lg text-[#ffefd2]">
            <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(video).replace(/</g, '\\u003c') }} />
            <article className="mx-auto max-w-4xl">
                <header className="mb-5 flex flex-wrap items-center justify-between gap-4">
                    <div>
                        <p className="text-sm uppercase tracking-widest text-[#ffc784]">Bande-annonce · 46 s</p>
                        <h1 className="font-heading text-5xl">War Seasons</h1>
                    </div>
                    {/* Une navigation complète laisse le serveur sélectionner Godot ou Phaser. */}
                    <a href={jeu.url} className="rounded border border-amber-100 bg-[#ffd18b] px-5 py-2 font-bold text-[#331932] hover:bg-amber-100">Jouer gratuitement</a>
                </header>
                <video className="aspect-video w-full rounded border border-[#bd8856]" controls playsInline preload="none"
                    poster={affiche} src={video.contentUrl} aria-label="Bande-annonce de War Seasons en pixel art en 2.5D" />
                <h2 className="mt-6 font-heading text-3xl text-[#ffd18b]">Quatre duchés, quatre saisons</h2>
                <p className="mt-2">{presentation}</p>
                <p className="mt-3">À Valfleur, surveille les berges. À Solkar, prépare tes balistes pour le Dragon solaire.
                    Traverse les brumes d’Akagane puis défie la Veilleuse des glaces à Nordheim.</p>
                <p className="mt-3">Essaie le solo sans compte. À deux, protège un château commun en coopération ou envoie tes monstres chez ton adversaire en duel.</p>
                <p className="mt-5 text-base">La vidéo montre la version ordinateur en pixel art en 2.5D. Sur mobile et tablette, le jeu conserve son rendu classique.</p>
                <a className="mt-3 inline-block text-[#ffd18b] underline" href="https://www.wkhach.dev/projets/kcd-formes">Lire les textes du trailer et découvrir les trois versions du jeu</a>
            </article>
        </main>
    )
}
