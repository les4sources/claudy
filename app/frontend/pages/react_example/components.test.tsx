import { screen } from '@testing-library/react'
import { describe, expect, it } from 'vitest'

import { renderPage } from '../../test/render_page'
import Components, { type Props } from './components'

const props: Props = {
  accounts: [{ value: '1', label: '601100 Achats buffets' }],
  submitUrl: '/exemple-react/socle',
  rows: [{ id: 7, name: 'Famille Dupont', dates: '24 → 26 déc.', paid: '120,00 €' }],
}

describe('Vitrine du socle', () => {
  it('pose les champs, le tableau et les fenêtres', () => {
    renderPage(Components, props)
    expect(screen.getByLabelText('Libellé')).toBeTruthy()
    expect(screen.getByRole('combobox', { name: 'Compte de charges' })).toBeTruthy()
    expect(screen.getByRole('cell', { name: 'Famille Dupont' })).toBeTruthy()
    expect(screen.getByRole('cell', { name: '120,00 €' }).getAttribute('data-label')).toBe('Encaissé')
  })

})
