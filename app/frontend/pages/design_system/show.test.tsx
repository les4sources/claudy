import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { CATALOG } from '../../components/design_system/catalog'
import type { DsProps } from '../../components/design_system/types'
import { renderPage } from '../../test/render_page'
import DesignSystem from './show'

const props = (slug: string | null, query: Partial<DsProps['query']> = {}): DsProps => ({
  slug,
  query: { q: '', statut: '', types: [], page: 1, tri: '', sens: 'asc', mois: '', jour: '', ...query },
  urls: { essai: '/design-system/essai', geste: '/design-system/geste', directUpload: '/du', blobTemplate: '/b/:signed_id/:filename' },
})

describe('Catalogue du design system', () => {
  it('liste tous les blocs dans le menu, chacun sous une adresse à lui', () => {
    renderPage(DesignSystem, props(null))
    const slugs = CATALOG.map((entry) => entry.slug)
    expect(new Set(slugs).size).toBe(slugs.length)
    const nav = screen.getByRole('navigation', { name: 'Blocs du design system' })
    CATALOG.forEach((entry) => expect(nav.querySelector(`a[href="/design-system/${entry.slug}"]`)).toBeTruthy())
  })

  // Chaque page doit se rendre sans planter : c'est la revue de Michael.
  it.each(CATALOG.map((entry) => entry.slug))('rend la page « %s »', (slug) => {
    renderPage(DesignSystem, props(slug))
    const entry = CATALOG.find((item) => item.slug === slug)
    expect(screen.getByRole('heading', { level: 1, name: entry?.title })).toBeTruthy()
  })

  it('filtre la liste d’exemple d’après l’adresse', () => {
    renderPage(DesignSystem, props('filtres', { q: 'famille', types: ['gite'] }))
    expect(screen.getByText('2 séjours')).toBeTruthy()
    expect(screen.getByRole('link', { name: 'Retirer le filtre Gîte' })).toBeTruthy()
  })

  it('dit qu’un bloc inconnu n’existe pas', () => {
    renderPage(DesignSystem, props('nimporte'))
    expect(screen.getByText('Ce bloc n’existe pas')).toBeTruthy()
  })
})
