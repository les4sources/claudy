import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { describe, expect, it, vi } from 'vitest'

import { Thread } from './Thread'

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
