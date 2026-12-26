import { render, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { TodoList, type TodoItem } from './TodoList'

const item = (label: string, state: TodoItem['state'], count: number | null = null): TodoItem => ({ label, state, count, detail: '', url: `/${label}` })

describe('TodoList', () => {
  it('met « Commencer » sur la première file à faire, et ne compte pas celles qui attendent', () => {
    render(<TodoList items={[item('Mails', 'done'), item('Factures', 'waiting', 2), item('Lignes', 'todo', 4), item('Mois', 'todo', 1)]} guideUrl="/guide" />)

    expect(screen.getByText('1 sur 3')).toBeTruthy()
    expect(screen.getAllByText('Commencer')).toHaveLength(1)
    expect(screen.getByText('Commencer').closest('a')?.getAttribute('href')).toBe('/Lignes')
  })
})
