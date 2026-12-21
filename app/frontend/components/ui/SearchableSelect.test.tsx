import { fireEvent, render, screen } from '@testing-library/react'
import { useState } from 'react'
import { describe, expect, it } from 'vitest'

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
    fireEvent.focus(field())
    fireEvent.change(field(), { target: { value: 'electricite' } })
    expect(screen.getAllByRole('option').map((o) => o.textContent)).toEqual(['612000 Électricité'])
  })

  it('se pilote au clavier et pose la valeur dans le champ caché', () => {
    const { container } = render(<Harness />)
    fireEvent.focus(field())
    fireEvent.keyDown(field(), { key: 'ArrowDown' })
    fireEvent.keyDown(field(), { key: 'Enter' })
    expect(screen.getByTestId('value').textContent).toBe('2')
    expect(field()).toHaveProperty('value', '612000 Électricité')
    expect(container.querySelector('input[type=hidden][name=account_id]')).toHaveProperty('value', '2')
    expect(screen.queryByRole('listbox')).toBeNull()
  })

  it('choisit à la souris', () => {
    render(<Harness />)
    fireEvent.focus(field())
    fireEvent.mouseDown(screen.getByRole('option', { name: '700100 Ventes bar' }))
    expect(screen.getByTestId('value').textContent).toBe('3')
  })

  it('ne garde jamais un texte qui ne correspond à rien', () => {
    render(<Harness initial="1" />)
    expect(field()).toHaveProperty('value', '601100 Achats buffets')
    fireEvent.focus(field())
    fireEvent.change(field(), { target: { value: 'zzz' } })
    expect(screen.getByText('Aucun résultat')).toBeTruthy()
    fireEvent.keyDown(field(), { key: 'Escape' })
    expect(field()).toHaveProperty('value', '601100 Achats buffets')
    expect(screen.getByTestId('value').textContent).toBe('1')
  })

  it('montre toutes les options tant que le texte est celui du choix', () => {
    render(<Harness initial="1" />)
    fireEvent.focus(field())
    expect(screen.getAllByRole('option')).toHaveLength(3)
  })

  it('revient à vide quand on efface un choix facultatif', () => {
    render(<Harness initial="1" clearable />)
    fireEvent.focus(field())
    fireEvent.change(field(), { target: { value: '' } })
    fireEvent.keyDown(field(), { key: 'Escape' })
    expect(screen.getByTestId('value').textContent).toBe('')
    expect(field()).toHaveProperty('value', '')
  })
})
