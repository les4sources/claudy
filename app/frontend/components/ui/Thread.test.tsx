import { act, fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { describe, expect, it, vi } from 'vitest'

import { Thread, type Comment } from './Thread'

describe('Thread', () => {
  it('envoie le message avec ses retours à la ligne, puis vide la zone', async () => {
    const onSend = vi.fn()
    render(<Thread comments={[]} onSend={onSend} />)
    const field = screen.getByLabelText('Ton message')
    fireEvent.change(field, { target: { value: '- pain\n- beurre\n' } })
    fireEvent.click(screen.getByRole('button', { name: 'Envoyer' }))
    expect(onSend).toHaveBeenCalledWith('<p>- pain<br>- beurre</p>')
    await waitFor(() => expect(field).toHaveProperty('value', ''))
  })

  it('garde le message quand l’envoi échoue, et le dit', async () => {
    render(<Thread comments={[]} onSend={() => Promise.reject(new Error('coupé'))} />)
    const field = screen.getByLabelText('Ton message')
    fireEvent.change(field, { target: { value: 'Le poêle fume' } })
    fireEvent.click(screen.getByRole('button', { name: 'Envoyer' }))
    expect((await screen.findByRole('alert')).textContent).toContain('n’est pas parti')
    expect(field).toHaveProperty('value', 'Le poêle fume')
  })
})

describe('Thread, corriger et supprimer', () => {
  const person = (name: string) => ({ name, initials: name[0], tone: 't', photoUrl: null })
  const comments: Comment[] = [
    { id: 1, author: person('Malau'), at: 'hier', html: '<p>Le mien</p>', mine: true, editable: true },
    { id: 2, author: person('Mael'), at: 'hier', html: '<p>Le sien</p>' },
  ]

  it('n’offre les gestes que sur les messages qu’on peut corriger, et demande avant de supprimer', async () => {
    const onDelete = vi.fn(() => Promise.resolve())
    render(<Thread comments={comments} onEdit={() => Promise.resolve()} onDelete={onDelete} />)

    expect(screen.getAllByRole('button', { name: 'Modifier' })).toHaveLength(1)
    fireEvent.click(screen.getByRole('button', { name: 'Supprimer' }))
    expect(onDelete).not.toHaveBeenCalled()
    const dialog = document.querySelector('dialog[open]') as HTMLElement
    await act(async () => {
      fireEvent.click(within(dialog).getByRole('button', { name: 'Supprimer' }))
    })
    expect(onDelete).toHaveBeenCalledWith(comments[0])
  })
})
