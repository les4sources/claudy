import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

import { sendVisit } from '../../utils/visits'
import { TodoList } from './TodoList'
import type { TaskList, Todo } from './types'

vi.mock('../../utils/visits', async (original) => ({ ...(await original<typeof import('../../utils/visits')>()), sendVisit: vi.fn() }))

const todo = (id: number, name: string, extra: Partial<Todo> = {}): Todo => ({
  id, name, url: `/tasks/${id}`, editUrl: `/tasks/${id}/edit`, due: null, done: false, inProgress: false, humans: [], ...extra,
})
const list: TaskList = {
  id: 7, name: 'Préparer', url: '/bundles/7',
  openTasks: [todo(1, 'Commander le bois'), todo(2, 'Prévenir les voisins', { humans: [{ name: 'Camille Renard', initials: 'CR', tone: 'mint', photoUrl: null }] })],
  doneTasks: [todo(3, 'Mesurer', { done: true })],
}

const show = () => render(<TodoList list={list} people={[]} projectId={4} tasksUrl="/tasks" />)

describe('TodoList', () => {
  beforeEach(() => {
    vi.mocked(sendVisit).mockReset().mockResolvedValue(undefined)
  })

  it('dit où en est le groupe et propose d’attribuer ce qui n’est à personne', () => {
    show()
    expect(screen.getByLabelText('1 sur 3 faites')).toBeTruthy()
    expect(screen.getByRole('link', { name: 'Attribuer « Commander le bois »' }).getAttribute('href')).toBe('/tasks/1/edit')
    expect(screen.queryByRole('link', { name: 'Attribuer « Prévenir les voisins »' })).toBeNull()
  })

  it('coche une action sans attendre, et revient en arrière si Rails refuse', async () => {
    vi.mocked(sendVisit).mockRejectedValue(new Error('refusé'))
    show()
    const box = screen.getByLabelText<HTMLInputElement>('Marquer « Commander le bois » comme faite')
    fireEvent.click(box)
    expect(box.checked).toBe(true)
    expect(sendVisit).toHaveBeenCalledWith('patch', '/tasks/1', { task: { status: 'closed' } })
    await waitFor(() => expect(box.checked).toBe(false))
  })

  it('demande un nom avant d’ajouter une action', () => {
    show()
    fireEvent.click(screen.getByRole('button', { name: 'Ajouter une action' }))
    fireEvent.click(screen.getByRole('button', { name: 'Ajouter l’action' }))
    expect(screen.getByText('Écris ce qu’il y a à faire.')).toBeTruthy()
  })
})
