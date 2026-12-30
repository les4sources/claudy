import { describe, expect, it, vi } from 'vitest'

import { addImage, fit } from './images'

describe('Les images d’un document', () => {
  it('sont ramenées à une taille raisonnable, jamais agrandies', () => {
    expect(fit(4032, 3024)).toEqual({ width: 1800, height: 1350 })
    expect(fit(800, 600)).toEqual({ width: 800, height: 600 })
  })

  it('rendent leur adresse, ou la raison du refus', async () => {
    const gif = new File(['GIF89a'], 'danse.gif', { type: 'image/gif' })
    const answer = vi.spyOn(globalThis, 'fetch').mockResolvedValueOnce(new Response(JSON.stringify({ url: '/documents/fichiers/5/images/9' })))
    expect(await addImage(gif, '/documents/fichiers/5/images')).toBe('/documents/fichiers/5/images/9')

    answer.mockResolvedValueOnce(new Response(JSON.stringify({ error: 'Trop lourde.' }), { status: 422 }))
    await expect(addImage(gif, '/documents/fichiers/5/images')).rejects.toThrow('Trop lourde.')
  })
})
