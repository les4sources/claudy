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

describe('Saisie en cours', () => {
  function Form({ onClose, dirty }: { onClose: () => void; dirty?: boolean }) {
    return (
      <Dialog open onClose={onClose} title="Ligne" dirty={dirty}>
        <input aria-label="Libellé" />
      </Dialog>
    )
  }
  const cross = () => fireEvent.click(screen.getByRole('button', { name: 'Fermer' }))

  it('demande avant de perdre ce qu’on a tapé', () => {
    const onClose = vi.fn()
    render(<Form onClose={onClose} />)
    fireEvent.input(screen.getByLabelText('Libellé'), { target: { value: 'Bois' } })
    cross()
    expect(onClose).not.toHaveBeenCalled()
    fireEvent.click(screen.getByRole('button', { name: 'Continuer' }))
    expect(screen.queryByText(/changements non enregistrés/)).toBeNull()
    cross()
    fireEvent.click(screen.getByRole('button', { name: 'Quitter sans enregistrer' }))
    expect(onClose).toHaveBeenCalledOnce()
  })

  it('ferme tout de suite sans saisie, ou quand l’écran dit que rien ne se perd', () => {
    const onClose = vi.fn()
    const { rerender } = render(<Form onClose={onClose} />)
    cross()
    expect(onClose).toHaveBeenCalledTimes(1)
    rerender(<Form onClose={onClose} dirty={false} />)
    fireEvent.input(screen.getByLabelText('Libellé'), { target: { value: 'Bois' } })
    cross()
    expect(onClose).toHaveBeenCalledTimes(2)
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
