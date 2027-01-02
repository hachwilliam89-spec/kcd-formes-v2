import type { MetadataRoute } from 'next'
import { SITE } from './referencement'

export default function sitemap(): MetadataRoute.Sitemap {
    return [{ url: SITE + '/' }, { url: SITE + '/bande-annonce' }]
}
