import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../test/render_page'
import RecentActivity from './recent_activity'

const entry = { id: 1, icon: 'bed' as const, at: '10h40', before: 'Nouvelle réservation pour', label: 'Chorale', href: '/bookings/1', platform: null, after: null, detail: null }

describe('Activité récente', () => {
  it('écrit une phrase dont seul le nom est un lien', () => {
    renderPage(RecentActivity, { days: [{ key: '2026-10-10', label: 'Hier', entries: [entry] }] })
    expect(screen.getByRole('link').textContent).toBe('Chorale')
    expect(screen.getByRole('link').parentElement!.textContent).toBe('Nouvelle réservation pour Chorale')
  })

  it('montre le logo de la plateforme à côté du nom', () => {
    renderPage(RecentActivity, { days: [{ key: '2026-10-10', label: 'Hier', entries: [{ ...entry, platform: 'airbnb' as const }] }] })
    expect(screen.getByRole('link').textContent).toBe('Chorale')
    expect(screen.getByRole('img', { name: 'Airbnb' })).toBeTruthy()
  })

  it('ne lie pas ce qui a été supprimé', () => {
    renderPage(RecentActivity, { days: [{ key: '2026-10-10', label: 'Hier', entries: [{ ...entry, before: null, href: null, after: 'a été supprimée' }] }] })
    expect(screen.queryByRole('link')).toBeNull()
    expect(screen.getByText('Chorale').parentElement!.textContent).toBe('Chorale a été supprimée')
  })

  it('le dit quand rien n’a bougé', () => {
    renderPage(RecentActivity, { days: [] })
    expect(screen.getByText('Rien de neuf')).toBeTruthy()
  })
})
