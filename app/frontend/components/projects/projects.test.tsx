import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { beforeEach, describe, expect, it, vi } from 'vitest'

const sendVisit = vi.fn().mockResolvedValue(undefined)
vi.mock('../../utils/visits', async (original) => ({ ...(await original<object>()), sendVisit: (...args: unknown[]) => sendVisit(...args) }))

import { AddBar } from './AddBar'
import { ForYou, Tasks } from './Tasks'
import type { Space, Task } from './types'
import { namesOf, told } from './words'

const ada = { id: 1, name: 'Ada Un', initials: 'AU', tone: 'sand', photoUrl: null, me: true }
const task = (id: number, name: string, more: Partial<Task> = {}): Task => ({
  id, name, url: `/tasks/${id}`, due: null, done: false, inProgress: false, sortDate: null, humans: [], mine: false,
  descriptionHtml: null, editUrl: `/tasks/${id}/edit`, takeUrl: `/tasks/${id}/take`, talkUrl: '#', messagesCount: 0, ...more,
})
const groups = [
  { id: 1, name: 'Préparer', url: '/bundles/1', tasks: [task(1, 'Libre'), task(2, 'À moi', { mine: true, humans: [ada] }), task(3, 'Finie', { done: true })] },
  { id: 2, name: 'Finir', url: '/bundles/2', tasks: [task(4, 'Autre libre')] },
]
const urls = { tasks: '/tasks', topics: '/projects/1/topics', notes: '/projects/1/notes', documents: '/projects/1/documents' } as Space['urls']
const bundles = [{ value: '1', label: 'Préparer' }]

beforeEach(() => sendVisit.mockClear())

describe('les mots', () => {
  it('nomme la personne qui regarde en dernier', () => {
    expect(namesOf([ada, { ...ada, name: 'Bob Deux', me: false }, { ...ada, name: 'Cléo Trois', me: false }])).toBe('Bob, Cléo et toi')
    expect(told(ada, 'a ajouté la tâche')).toBe('Tu as ajouté la tâche')
  })
})

describe('les tâches', () => {
  it('se filtrent sans quitter la page, avec leur compte', () => {
    render(<Tasks groups={groups} initialFilter="open" openTask={null} projectId={1} bundlesUrl="/bundles" />)
    expect(screen.queryByText('Finie')).toBeNull()
    expect(screen.getByText(/1 sur 3/)).toBeTruthy()

    fireEvent.click(screen.getByRole('button', { name: 'Libres 2' }))
    expect(screen.queryByText('À moi')).toBeNull()
    fireEvent.click(screen.getByRole('button', { name: 'Faites 1' }))
    expect(screen.getByText('Finie')).toBeTruthy()
    expect(screen.queryByRole('heading', { name: 'Finir' })).toBeNull()
  })

  it('se prennent en main d’un clic', () => {
    render(<Tasks groups={groups} initialFilter="open" openTask={null} projectId={1} bundlesUrl="/bundles" />)
    fireEvent.click(screen.getByRole('button', { name: 'Je m’en occupe : Libre' }))
    expect(sendVisit).toHaveBeenCalledWith('post', '/tasks/1/take')
  })

  it('montrent d’abord les miennes, puis combien cherchent quelqu’un', () => {
    render(<ForYou groups={groups} freeUrl="#libres" />)
    const items = within(screen.getByRole('region', { name: 'Pour toi' })).getAllByRole('listitem')
    expect(items).toHaveLength(2)
    expect(items[1].textContent).toBe('2 tâches cherchent quelqu’un')
  })
})

describe('la barre d’ajout', () => {
  const bar = (props = {}) => render(<AddBar kind="task" focused={false} onKind={() => {}} projectId={1} bundles={bundles} draft={null} urls={urls} {...props} />)

  it('ajoute une tâche et se vide pour la suivante', async () => {
    bar()
    const field = screen.getByLabelText('Qu’y a-t-il à faire ?') as HTMLInputElement
    fireEvent.change(field, { target: { value: 'Vider le grenier' } })
    fireEvent.submit(field.form as HTMLFormElement)
    expect(sendVisit).toHaveBeenCalledWith('post', '/tasks', { task: { name: 'Vider le grenier', bundle_id: '1', project_id: 1 } })
    await waitFor(() => expect(field.value).toBe(''))
  })

  it('garde ce qui est tapé quand l’envoi est refusé', async () => {
    sendVisit.mockRejectedValueOnce(new Error('refus'))
    bar()
    const field = screen.getByLabelText('Qu’y a-t-il à faire ?') as HTMLInputElement
    fireEvent.change(field, { target: { value: 'Doublon' } })
    fireEvent.submit(field.form as HTMLFormElement)
    await waitFor(() => expect(sendVisit).toHaveBeenCalled())
    expect(field.value).toBe('Doublon')
  })

  it('lance une discussion sur une tâche, avec un premier message', () => {
    bar({ kind: 'topic', draft: { taskId: 4, title: 'Autre libre' } })
    fireEvent.change(screen.getByLabelText('Ton message'), { target: { value: 'On commence quand ?' } })
    fireEvent.click(screen.getByRole('button', { name: 'Lancer' }))
    expect(sendVisit).toHaveBeenCalledWith('post', '/projects/1/topics', { topic: { title: 'Autre libre', body: 'On commence quand ?', task_id: 4 } }, expect.anything())
  })
})
