import { render, screen } from '@testing-library/react'
import { expect, it } from 'vitest'

import { SplitBar } from './SplitBar'

it('dit chaque part en mots et tait celles qui sont vides', () => {
  render(
    <SplitBar
      label="Heures"
      segments={[
        { label: 'Fait', value: 2, text: '2h', tone: 'green' },
        { label: 'Abandonné', value: 0, text: '0h', tone: 'grey' },
      ]}
    />,
  )
  expect(screen.getByRole('img', { name: 'Heures : Fait 2h' })).toBeTruthy()
  expect(screen.queryByText('Abandonné')).toBeNull()
})
