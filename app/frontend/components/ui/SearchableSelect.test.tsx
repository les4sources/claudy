import { act, fireEvent, render, screen } from '@testing-library/react'
import { useState } from 'react'
import { describe, expect, it } from 'vitest'

import { Dialog } from './Dialog'
import { SearchableSelect, type SelectOption } from './SearchableSelect'

const accounts: SelectOption[] = [
  { value: 1, label: '601100 Achats buffets' },
  { value: 2, label: '612000 Électricité' },
  { value: 3, label: '700100 Ventes bar' },
]

function Harness({ initial = '', clearable = false }: { initial?: string; clearable?: boolean }) {
  const [value, setValue] = useState(initial)
  return (
    <form>
      <SearchableSelect label="Compte" name="account_id" options={accounts} value={value} onChange={setValue} clearable={clearable} />
      <output data-testid="value">{value}</output>
    </form>
  )
}

const field = () => screen.getByRole('combobox', { name: 'Compte' })

describe('SearchableSelect', () => {
  it('cherche sans casse ni accents', () => {
    render(<Harness />)
    fireEvent.click(field())
    fireEvent.change(field(), { target: { value: 'electricite' } })
    expect(screen.getAllByRole('option').map((o) => o.textContent)).toEqual(['612000 Électricité'])
  })

  it('se pilote au clavier et pose la valeur dans le champ caché', () => {
    const { container } = render(<Harness />)
    fireEvent.click(field())
    fireEvent.keyDown(field(), { key: 'ArrowDown' })
    fireEvent.keyDown(field(), { key: 'ArrowDown' })
    fireEvent.keyDown(field(), { key: 'Enter' })
    expect(screen.getByTestId('value').textContent).toBe('2')
    expect(field()).toHaveProperty('value', '612000 Électricité')
    expect(container.querySelector('input[type=hidden][name=account_id]')).toHaveProperty('value', '2')
    expect(screen.queryByRole('listbox')).toBeNull()
  })

  it('choisit à la souris', () => {
    render(<Harness />)
    fireEvent.click(field())
    fireEvent.mouseDown(screen.getByRole('option', { name: '700100 Ventes bar' }))
    expect(screen.getByTestId('value').textContent).toBe('3')
  })

  it('ne garde jamais un texte qui ne correspond à rien', () => {
    render(<Harness initial="1" />)
    expect(field()).toHaveProperty('value', '601100 Achats buffets')
    fireEvent.click(field())
    fireEvent.change(field(), { target: { value: 'zzz' } })
    expect(screen.getByText('Aucun résultat')).toBeTruthy()
    fireEvent.keyDown(field(), { key: 'Escape' })
    expect(field()).toHaveProperty('value', '601100 Achats buffets')
    expect(screen.getByTestId('value').textContent).toBe('1')
  })

  it('montre toutes les options tant que le texte est celui du choix', () => {
    render(<Harness initial="1" />)
    fireEvent.click(field())
    expect(screen.getAllByRole('option')).toHaveLength(3)
  })

  it('revient à vide quand on efface un choix facultatif', () => {
    render(<Harness initial="1" clearable />)
    fireEvent.click(field())
    fireEvent.change(field(), { target: { value: '' } })
    fireEvent.keyDown(field(), { key: 'Escape' })
    expect(screen.getByTestId('value').textContent).toBe('')
    expect(field()).toHaveProperty('value', '')
  })

  it('ne s’ouvre pas en passant au clavier, et Entrée n’y change rien', () => {
    render(<Harness initial="3" />)
    act(() => field().focus())
    expect(screen.queryByRole('listbox')).toBeNull()
    fireEvent.keyDown(field(), { key: 'Enter' })
    expect(screen.getByTestId('value').textContent).toBe('3')
  })

  it('ouvert sans avoir cherché, Entrée garde le choix', () => {
    render(<Harness initial="3" />)
    fireEvent.click(field())
    fireEvent.keyDown(field(), { key: 'Enter' })
    expect(screen.getByTestId('value').textContent).toBe('3')
  })

  it('sélectionne tout le libellé au clic : taper remplace', () => {
    render(<Harness initial="1" />)
    const input = field() as HTMLInputElement
    fireEvent.click(input)
    expect([input.selectionStart, input.selectionEnd]).toEqual([0, input.value.length])
  })

  it('pose sa liste dans la fenêtre ouverte, pas derrière', () => {
    render(
      <Dialog open onClose={() => undefined} title="Fiche">
        <Harness />
      </Dialog>,
    )
    fireEvent.click(field())
    expect(screen.getByRole('listbox').closest('dialog')).toBeTruthy()
  })
})
