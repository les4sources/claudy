import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../test/render_page'
import { phraseFor } from './phrase'
import Show, { type Props } from './show'

const props: Props = {
  days: 14,
  dayChoices: [7, 14, 30],
  arrivals: [
    { id: 1, name: 'Élodie Durand', dates: '18 → 20 déc.', status: { kind: 'ok', label: 'Confirmé' }, url: '/stays/1' },
    { id: 2, name: 'Scouts de Namur', dates: '22 → 27 déc.', status: { kind: 'pre', label: 'Pré-confirmé' }, url: '/stays/2' },
  ],
}

describe('Exemple React', () => {
  it('affiche les arrivées reçues de Rails, avec leur statut', () => {
    renderPage(Show, props)

    expect(screen.getByRole('heading', { level: 1, name: 'Exemple React' })).toBeTruthy()
    expect(screen.getByText(/Salut Malau/)).toBeTruthy()
    expect(screen.getByRole('link', { name: 'Élodie Durand' }).getAttribute('href')).toBe('/stays/1')
    expect(screen.getByText('Pré-confirmé')).toBeTruthy()
  })

  it('filtre la liste sans casse ni accents, sans aller-retour serveur', () => {
    renderPage(Show, props)

    fireEvent.change(screen.getByRole('searchbox', { name: 'Chercher un séjour' }), { target: { value: 'elodie' } })

    expect(screen.getByRole('link', { name: 'Élodie Durand' })).toBeTruthy()
    expect(screen.queryByRole('link', { name: 'Scouts de Namur' })).toBeNull()
  })

  it('dit quand il n’y a rien', () => {
    renderPage(Show, { ...props, arrivals: [] })

    expect(screen.getByText('Aucune arrivée dans les 14 prochains jours.')).toBeTruthy()
  })

  it('marque la période choisie', () => {
    renderPage(Show, props)

    expect(screen.getByRole('link', { name: '14 jours' }).getAttribute('aria-current')).toBe('page')
    expect(screen.getByRole('link', { name: '7 jours' }).getAttribute('aria-current')).toBeNull()
  })

  it('accorde la phrase au nombre', () => {
    expect(phraseFor(0, 7)).toBe('aucune arrivée dans les 7 prochains jours')
    expect(phraseFor(1, 7)).toBe('une arrivée dans les 7 prochains jours')
    expect(phraseFor(3, 7)).toBe('3 arrivées dans les 7 prochains jours')
  })
})
