import { render, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { Card } from './Card'
import { PageHeader } from './PageHeader'

const litPanes = () => document.querySelectorAll('.ui-bay .is-lit').length

describe('La fenêtre allumée', () => {
  it('allume une vitre par chose qui attend, et les nomme', () => {
    render(<PageHeader title="Séjour" waiting={['le repas', 'l’acompte']} />)
    expect(litPanes()).toBe(2)
    expect(screen.getByText(/Ça attend/).parentElement?.textContent).toContain('le repas, l’acompte')
  })

  it('n’allume jamais plus de quatre vitres, mais nomme tout', () => {
    render(<PageHeader title="Séjour" waiting={['a', 'b', 'c', 'd', 'e']} />)
    expect(litPanes()).toBe(4)
    expect(document.querySelector('.ui-phead-w')?.textContent).toContain('a, b, c, d, e')
  })

  it('distingue « rien n’attend » de « l’écran n’en sait rien »', () => {
    const { rerender } = render(<PageHeader title="Séjour" waiting={[]} />)
    expect(litPanes()).toBe(0)
    expect(screen.getByText('Rien n’attend de réponse.')).toBeTruthy()
    rerender(<PageHeader title="Séjour" />)
    expect(document.querySelector('.ui-phead-w')).toBeNull()
  })

  it('dit que la dernière chose est réglée, seulement si elle l’a été sous nos yeux', () => {
    const { rerender } = render(<Card title="À valider" waiting={0}>…</Card>)
    expect(screen.getByRole('status').textContent).toBe('')
    rerender(<Card title="À valider" waiting={1}>…</Card>)
    rerender(<Card title="À valider" waiting={0}>…</Card>)
    expect(screen.getByRole('status').textContent).toBe('Plus rien n’attend')
    expect(document.querySelector('.ui-card.is-out')).toBeTruthy()
    rerender(<Card title="À valider" waiting={2}>…</Card>)
    expect(screen.getByRole('status').textContent).toBe('')
    expect(document.querySelector('.ui-card.is-out')).toBeNull()
  })

  it('éteint les vitres de l’en-tête, mais pas en passant à une autre fiche', () => {
    const { rerender } = render(<PageHeader title="Famille Dupont" waiting={['le repas', 'l’acompte']} />)
    rerender(<PageHeader title="Famille Dupont" waiting={[]} />)
    expect(document.querySelectorAll('.ui-bay .is-out').length).toBe(2)
    expect(screen.getByRole('status').textContent).toContain('Plus rien n’attend')
    rerender(<PageHeader title="Scouts de Ciney" waiting={[]} />)
    expect(document.querySelector('.ui-bay .is-out')).toBeNull()
    expect(screen.getByText('Rien n’attend de réponse.')).toBeTruthy()
  })

  it('allume la carte pour ce qui attend, pas pour un simple compte', () => {
    const { rerender } = render(<Card title="Porteurs" badge={12}>…</Card>)
    expect(document.querySelector('.ui-card.is-lit')).toBeNull()
    rerender(<Card title="À valider" waiting={1}>…</Card>)
    expect(document.querySelector('.ui-card.is-lit')).toBeTruthy()
    expect(screen.getByText('1 attend')).toBeTruthy()
  })
})
