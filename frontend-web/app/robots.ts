import type { MetadataRoute } from 'next'
import { SITE } from './referencement'

export default function robots(): MetadataRoute.Robots {
    return {
        rules: { userAgent: '*', allow: '/', disallow: ['/api/', '/ws/'] },
        sitemap: SITE + '/sitemap.xml',
    }
}
