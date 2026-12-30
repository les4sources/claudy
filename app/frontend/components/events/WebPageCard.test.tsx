import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../test/render_page'
import { WebPageCard } from './WebPageCard'

const page = { url: 'https://www.les4sources.be/evenements/concert', statsUrl: 'https://stats.example.org' }
const card = (props: object) => renderPage(WebPageCard as never, { page, editUrl: '/events/1/edit', ...props } as never)

describe('WebPageCard', () => {
  it('propose d’ajouter la page tant qu’elle manque', () => {
    card({ page: null })
    expect(screen.getByRole('link', { name: 'Ajouter la page web' }).getAttribute('href')).toBe('/events/1/edit')
  })

  it('montre les visiteurs et leurs sources', () => {
    card({ visits: { error: null, data: { visitors: 42, pageviews: 60, recent: 7, sources: [{ label: 'Facebook', visitors: 30 }] } } })
    expect(screen.getByText('42')).toBeTruthy()
    expect(screen.getByText('dont 7 ces 30 derniers jours')).toBeTruthy()
    expect(screen.getByText('Facebook')).toBeTruthy()
  })

  it('dit pourquoi les chiffres manquent', () => {
    card({ visits: { data: null, error: 'Plausible ne répond pas pour l’instant.' } })
    expect(screen.getByText(/ne répond pas/)).toBeTruthy()
  })
})
