import { fireEvent, screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../test/render_page'
import { PageFrame } from './PageFrame'

function Page() {
  return (
    <PageFrame>
      <p>La page</p>
    </PageFrame>
  )
}

describe('Flash', () => {
  it('montre le message de Rails au-dessus de la page, et se ferme', () => {
    renderPage(Page, {}, undefined, { notice: 'C’est enregistré.', alert: 'Le montant manque.' })
    expect(screen.getByRole('status').textContent).toContain('C’est enregistré.')
    expect(screen.getByRole('alert').textContent).toContain('Le montant manque.')
    expect(screen.getByText('La page')).toBeTruthy()
    fireEvent.click(screen.getAllByRole('button', { name: 'Fermer le message' })[0])
    expect(screen.queryByRole('status')).toBeNull()
  })

  it('ne pose rien sans message', () => {
    renderPage(Page, {})
    expect(document.querySelector('.ui-flash-list')).toBeNull()
  })
})
