import { fireEvent, render, screen } from '@testing-library/react'
import { describe, expect, it, vi } from 'vitest'

import { PeoplePicker } from './PeoplePicker'

const NAMES = ['Camille Dufour', 'Camille Noël', 'Noé Lambert', 'Inès Renard', 'Jules Martin', 'Léa Fontaine', 'Hugo Dubois', 'Zoé Lemaire', 'Théo Simon']
const people = NAMES.map((name, index) => ({ id: index + 1, name, initials: name[0], tone: 'y', photoUrl: null }))

describe('PeoplePicker', () => {
  it('n’écrit que les prénoms, garde le nom entier au survol et le trouve par le nom', () => {
    const onChange = vi.fn()
    render(<PeoplePicker label="Qui" people={people} selected={[]} onChange={onChange} multiple />)
    const noe = screen.getByRole('button', { name: 'Noé Lambert' })
    expect(noe.textContent).toBe('NNoé')
    expect(noe.title).toBe('Noé Lambert')
    expect(screen.getByRole('button', { name: 'Camille Dufour' }).textContent).toBe('CCamille D.')

    fireEvent.change(screen.getByRole('searchbox'), { target: { value: 'noel' } })
    const [only, ...others] = screen.getAllByRole('button')
    expect(others).toEqual([])
    // Le libellé ne change pas pendant la recherche.
    expect(only.textContent).toBe('CCamille N.')
    fireEvent.click(only)
    expect(onChange).toHaveBeenCalledWith([2])
  })
})
