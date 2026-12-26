import { router } from '@inertiajs/react'
import { fireEvent, render, screen, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { SlotGrid, type SlotCalendar } from './SlotGrid'

const day = (number: number) => ({ date: `2027-01-0${number}`, weekday: 'lun', number, label: `lundi ${number} janvier`, weekend: false, today: false })

const calendar: SlotCalendar = {
  label: 'Janvier 2027',
  previous: { label: 'Décembre', href: '/e/1?month=2026-12' },
  next: { label: 'Février', href: '/e/1?month=2027-02' },
  currentUrl: null,
  days: [day(1), day(2), day(3), day(4)],
  rows: [{ time: '08:00', label: '8h', cells: [{ state: 'past' }, { state: 'free' }, { state: 'taken', booked: 0, url: '/s/3' }, { state: 'taken', booked: 6, url: '/s/4' }] }],
  createUrl: '/e/1/slots?month=2027-01',
}

afterEach(() => vi.restoreAllMocks())

describe('SlotGrid', () => {
  it('pose un créneau d’un clic, une seule fois tant que Rails n’a pas répondu', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    render(<SlotGrid calendar={calendar} editable />)
    const free = screen.getByRole('button', { name: 'Poser un créneau le lundi 2 janvier à 8h' })
    fireEvent.click(free)
    fireEvent.click(free)

    expect(visit).toHaveBeenCalledOnce()
    expect(visit).toHaveBeenCalledWith(
      calendar.createUrl,
      expect.objectContaining({ method: 'post', async: true, data: { experience_availability: { available_on: '2027-01-02', starts_at: '08:00' } } }),
    )
  })

  it('retire un créneau libre sans demander, un créneau réservé après confirmation', () => {
    const visit = vi.spyOn(router, 'visit').mockImplementation(() => {})
    render(<SlotGrid calendar={calendar} editable />)
    fireEvent.click(screen.getByTitle('Retirer le créneau du lundi 3 janvier à 8h'))
    expect(visit).toHaveBeenLastCalledWith('/s/3', expect.objectContaining({ method: 'delete' }))

    fireEvent.click(screen.getByTitle('Retirer le créneau du lundi 4 janvier à 8h'))
    expect(visit).toHaveBeenCalledOnce()
    const dialog = screen.getByRole('dialog', { name: 'Retirer ce créneau ?' })
    expect(dialog.textContent).toContain('6 participants')
    fireEvent.click(within(dialog).getByRole('button', { name: 'Retirer le créneau' }))
    expect(visit).toHaveBeenLastCalledWith('/s/4', expect.objectContaining({ method: 'delete' }))
  })

  it('ne propose aucun geste en lecture seule', () => {
    render(<SlotGrid calendar={calendar} editable={false} />)
    expect(screen.queryAllByRole('button')).toHaveLength(0)
  })
})
