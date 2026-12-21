import { act, fireEvent, render, screen } from '@testing-library/react'
import { describe, expect, it, vi } from 'vitest'

import { formatCents } from '../../utils/money'
import { Facts } from './Facts'
import { FormErrors } from './Field'
import { Money } from './Money'
import { pageWindow } from './Pagination'
import { Steps } from './Progress'
import { Toast } from './Toast'
import { Tooltip } from './Tooltip'

describe('Blocs du design system', () => {
  it('écrit les montants au format belge, signe compris', () => {
    expect(formatCents(123450).replace(/\s/g, ' ')).toBe('1 234,50 €')
    render(<Money cents={-4200} signed />)
    const out = document.querySelector('.ui-money-v')
    expect(out?.className).toContain('is-out')
    expect(out?.textContent).toContain('−42,00')
  })

  it('montre « … » entre les pages éloignées', () => {
    expect(pageWindow(6, 20)).toEqual([1, null, 5, 6, 7, null, 20])
    expect(pageWindow(1, 3)).toEqual([1, 2, 3])
    expect(pageWindow(3, 6)).toEqual([1, 2, 3, 4, 5, 6])
  })

  it('dit qu’une valeur de fiche manque au lieu de laisser un trou', () => {
    render(<Facts items={[{ label: 'Téléphone', value: '' }, { label: 'Client', value: 'Famille Dupont' }]} />)
    expect(screen.getByText('Pas encore renseigné')).toBeTruthy()
    expect(screen.getByText('Famille Dupont')).toBeTruthy()
  })

  it('résume les erreurs de Rails avec le libellé de chaque champ', () => {
    render(<FormErrors errors={{ 'essai.amountCents': 'Le montant doit être plus grand que zéro.', 'essai.label': undefined }} labels={{ amountCents: 'Montant' }} />)
    expect(screen.getByRole('alert').textContent).toContain('Un champ est à revoir')
    expect(screen.getByText('Montant')).toBeTruthy()
  })

  it('mène de l’erreur au champ', () => {
    render(
      <form>
        <FormErrors errors={{ 'essai.amountCents': 'À revoir.' }} labels={{ amountCents: 'Montant' }} fieldIds={{ amountCents: 'montant' }} />
        <input id="montant" />
      </form>,
    )
    fireEvent.click(screen.getByRole('link', { name: /Montant/ }))
    expect(document.activeElement?.id).toBe('montant')
  })

  it('ne rend rien sans erreur', () => {
    const { container } = render(<FormErrors errors={{}} />)
    expect(container.innerHTML).toBe('')
  })

  it('annule un geste depuis le message en bas d’écran, et part seul ensuite', () => {
    vi.useFakeTimers()
    const undo = vi.fn()
    const close = vi.fn()
    render(<Toast message="Action archivée." onUndo={undo} onClose={close} />)
    fireEvent.click(screen.getByText('Annuler'))
    expect(undo).toHaveBeenCalledOnce()
    expect(close).toHaveBeenCalledOnce()
    act(() => vi.advanceTimersByTime(6000))
    expect(close).toHaveBeenCalledTimes(2)
    vi.useRealTimers()
  })

  it('montre l’infobulle au clavier', () => {
    render(
      <Tooltip text="Copier le lien">
        <button type="button">Copier</button>
      </Tooltip>,
    )
    const tip = screen.getByRole('tooltip', { hidden: true })
    expect(tip.hidden).toBe(true)
    fireEvent.focus(screen.getByText('Copier'))
    expect(tip.hidden).toBe(false)
  })

  it('marque l’étape en cours', () => {
    render(<Steps label="Rassemblement" steps={[{ label: 'Triage', state: 'done' }, { label: 'Décisions', state: 'now' }]} />)
    expect(document.querySelector('[aria-current="step"]')?.textContent).toContain('Décisions')
  })
})
