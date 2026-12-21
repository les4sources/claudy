import { fireEvent, render, screen } from '@testing-library/react'
import { useState } from 'react'
import { describe, expect, it, vi } from 'vitest'

import { Confirm, Dialog } from './Dialog'

function Harness() {
  const [open, setOpen] = useState(false)
  return (
    <>
      <button type="button" onClick={() => setOpen(true)}>
        Ouvrir
      </button>
      <Dialog kind="drawer" open={open} onClose={() => setOpen(false)} title="Fiche">
        <p>Contenu</p>
      </Dialog>
    </>
  )
}

describe('Dialog', () => {
  it('s’ouvre et se ferme par la croix', () => {
    render(<Harness />)
    expect(screen.queryByText('Contenu')).toBeNull()
    fireEvent.click(screen.getByText('Ouvrir'))
    expect(screen.getByText('Contenu')).toBeTruthy()
    expect(document.querySelector('dialog')?.hasAttribute('open')).toBe(true)
    fireEvent.click(screen.getByRole('button', { name: 'Fermer' }))
    expect(screen.queryByText('Contenu')).toBeNull()
    expect(document.querySelector('dialog')?.hasAttribute('open')).toBe(false)
  })
})

describe('Confirm', () => {
  it('confirme ou annule', () => {
    const onConfirm = vi.fn()
    const onCancel = vi.fn()
    render(
      <Confirm open title="Supprimer ?" confirmLabel="Supprimer" danger onConfirm={onConfirm} onCancel={onCancel}>
        Rien ne sera gardé.
      </Confirm>,
    )
    fireEvent.click(screen.getByRole('button', { name: 'Supprimer' }))
    expect(onConfirm).toHaveBeenCalledOnce()
    fireEvent.click(screen.getByRole('button', { name: 'Annuler' }))
    expect(onCancel).toHaveBeenCalled()
  })
})
