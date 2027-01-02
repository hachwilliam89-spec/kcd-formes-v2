import { render, screen } from '@testing-library/react'
import { expect, it } from 'vitest'
import BandeAnnonce, { metadata } from './page'
import sitemap from '../sitemap'
import robots from '../robots'

it('publie une page vidéo avec le même visuel pour le lecteur et les partages', () => {
    const { container } = render(<BandeAnnonce />)
    const lecteur = screen.getByLabelText(/Bande-annonce de War Seasons/)
    const video = JSON.parse(container.querySelector('script[type="application/ld+json"]')?.textContent ?? '{}')
    expect(video['@type']).toBe('VideoObject')
    expect(video.contentUrl).toBe(lecteur.getAttribute('src'))
    expect(video.thumbnailUrl).toBe('https://kcd-formes.fr' + lecteur.getAttribute('poster'))
    expect(metadata.openGraph?.images).toEqual([expect.objectContaining({ url: video.thumbnailUrl })])
    expect(metadata.twitter?.images).toEqual([video.thumbnailUrl])
    expect(sitemap().map(page => page.url)).toEqual(['https://kcd-formes.fr/', metadata.alternates?.canonical])
    expect(robots().sitemap).toBe('https://kcd-formes.fr/sitemap.xml')
})
