import { fireEvent, render, screen } from '@testing-library/react'
import { describe, expect, it, vi } from 'vitest'

import { Button } from './Button'
import { Menu } from './Menu'
import { Table, type Column } from './Table'

describe('Button', () => {
  it('en cours : le dit, garde le focus et ne part pas deux fois', () => {
    const onClick = vi.fn()
    render(
      <Button loading onClick={onClick}>
        Enregistrer
      </Button>,
    )
    const button = screen.getByRole('button', { name: 'Enregistrer' })
    expect(button.getAttribute('aria-busy')).toBe('true')
    expect(button).toHaveProperty('disabled', false)
    fireEvent.click(button)
    expect(onClick).not.toHaveBeenCalled()
  })

  it('en cours, n’envoie pas le formulaire', () => {
    const onSubmit = vi.fn((event) => event.preventDefault())
    render(
      <form onSubmit={onSubmit}>
        <Button type="submit" loading>
          Enregistrer
        </Button>
      </form>,
    )
    fireEvent.click(screen.getByRole('button'))
    expect(onSubmit).not.toHaveBeenCalled()
  })
})

describe('Menu', () => {
  it('se pilote au clavier et rend le focus à son bouton', () => {
    const onDelete = vi.fn()
    render(
      <Menu
        label="Actions"
        items={[
          { label: 'Ouvrir', href: '#fiche' },
          { label: 'Envoyer', disabled: true, onSelect: () => undefined },
          { label: 'Supprimer', danger: true, onSelect: onDelete },
        ]}
      />,
    )
    const button = screen.getByRole('button', { name: 'Actions' })
    button.focus()
    fireEvent.click(button)
    expect(screen.getByRole('menuitem', { name: 'Ouvrir' }).getAttribute('href')).toBe('#fiche')
    fireEvent.keyDown(screen.getByRole('menu'), { key: 'End' })
    expect(document.activeElement).toBe(screen.getByRole('menuitem', { name: 'Supprimer' }))
    fireEvent.keyDown(document.activeElement!, { key: 'Escape' })
    expect(screen.queryByRole('menu')).toBeNull()
    expect(document.activeElement).toBe(button)
    fireEvent.click(button)
    fireEvent.click(screen.getByRole('menuitem', { name: 'Supprimer' }))
    expect(onDelete).toHaveBeenCalledOnce()
  })
})

describe('Table', () => {
  type Line = { id: number; name: string; total: number }
  const columns: Column<Line>[] = [
    { key: 'name', label: 'Client', render: (line) => line.name },
    { key: 'total', label: 'Total', align: 'right', render: (line) => line.total },
  ]

  it('met les totaux sous leur colonne et déplie une ligne', () => {
    render(
      <Table
        columns={columns}
        rows={[{ id: 1, name: 'Dupont', total: 40 }, { id: 2, name: 'Martin', total: 60 }]}
        rowKey={(line) => line.id}
        totals={{ label: 'Total', values: { total: '100' } }}
        detail={(line) => (line.id === 2 ? 'Détail de Martin' : null)}
      />,
    )
    const cells = [...document.querySelectorAll('tfoot tr > *')].map((cell) => cell.textContent)
    expect(cells).toEqual(['Total', '100'])
    expect(screen.getByText('Détail de Martin').closest('td')?.getAttribute('colspan')).toBe('2')
    expect(screen.getAllByText(/^Détail/)).toHaveLength(1)
  })
})
