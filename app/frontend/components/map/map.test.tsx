import { fireEvent, render, screen } from '@testing-library/react'
import type { ReactNode } from 'react'
import { describe, expect, it, vi } from 'vitest'

import Notebook, { type NotebookTask } from '../../pages/map_tasks/index'
import { MONTHS } from './months'

vi.mock('@inertiajs/react', () => ({
  Head: () => null,
  Link: ({ children, href }: { children: ReactNode; href: string }) => <a href={href}>{children}</a>,
  router: {},
}))

describe('le carnet', () => {
  const task: NotebookTask = { id: 1, label: 'Fauche', detail: 'Terrain', months: [3, 10], notes: null, subject: { name: 'La prairie', url: '/map?feature=1' } }
  const months = MONTHS.map((name, index) => ({ number: index + 1, name, abbr: name.slice(0, 3), tasks: task.months.includes(index + 1) ? [task] : [] }))

  it('ouvre le mois en cours, puis celui qu’on choisit', () => {
    render(<Notebook months={months} undated={[]} currentMonth={3} sectors={[]} />)
    expect(screen.getByRole('heading', { name: /mars/ })).toBeTruthy()
    expect(screen.getByText(/aussi en octobre/)).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'avril : 0 tâche' }))
    expect(screen.getByText('Aucune tâche ce mois-là.')).toBeTruthy()
    expect(screen.getByRole('button', { name: /mars, ce mois-ci : 1 tâche/ }).getAttribute('aria-pressed')).toBe('false')
  })
})
