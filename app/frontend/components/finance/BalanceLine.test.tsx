import { render, screen } from '@testing-library/react'
import { expect, test } from 'vitest'

import { BalanceLine, nearest } from './BalanceLine'

const point = (x: number, more = {}) => ({ x, y: 50, projected: false, date: '1 mars 2026', balance: '10,00 €', negative: false, movements: [], more: 0, ...more })

test('le point survolé est le plus proche en abscisse', () => {
  const points = [point(10), point(20), point(50)]
  expect(nearest(points, 32)?.x).toBe(20)
  expect(nearest(points, 400)?.x).toBe(50)
  expect(nearest([], 5)).toBeNull()
})

test('sans solde, une phrase à la place de la courbe', () => {
  const { container } = render(<BalanceLine chart={{ empty: true, title: 'Trésorerie', description: 'Aucun solde à afficher.' }} />)
  expect(screen.getByText('Aucun solde à afficher.')).toBeTruthy()
  expect(container.querySelector('svg')).toBeNull()
})

test('la courbe se décrit en mots et marque chaque marche projetée', () => {
  const { container } = render(
    <BalanceLine
      chart={{
        empty: false, title: 'Trésorerie', description: 'Solde au 1 mars : 10 €.', width: 500, height: 260, axis: 60, baseline: 236,
        zero: null, todayX: 200, history: '60,50 200,50', projection: '200,50 300,50 300,80', grid: [{ y: 236, label: '0 €' }],
        months: [{ x: 100, label: 'fév' }], points: [point(60), point(200, { projected: true }), point(300, { projected: true })],
        lowest: { x: 300, y: 80, label: '5 €', below: true, anchor: 'middle' },
      }}
    />,
  )
  expect(screen.getByRole('img', { name: 'Solde au 1 mars : 10 €.' })).toBeTruthy()
  expect(container.querySelectorAll('.ui-line-step')).toHaveLength(2)
  expect(container.querySelector('.ui-line-low-t')?.textContent).toBe('5 €')
})
