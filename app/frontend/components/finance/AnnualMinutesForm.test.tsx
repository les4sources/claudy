import { fireEvent, screen } from '@testing-library/react'
import { router } from '@inertiajs/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { AnnualMinutesForm, daysBetween, type AnnualMinutesFormProps } from './AnnualMinutesForm'

const props: AnnualMinutesFormProps = {
  yearId: '7',
  yearLabel: '2025',
  rules: { ofMeeting: 'de la réunion des administrateurs', memberLabel: 'Administrateur·rice', members: 'administrateurs', noticeDays: 15, shares: false, remembersPeople: true },
  deadline: { date: '2026-06-30', label: '30 juin 2026' },
  attendances: [
    { value: '', label: 'À confirmer' },
    { value: 'present', label: 'Présent·e' },
  ],
  meeting: { heldOn: '', convenedOn: '', startedAt: '', place: '', chair: '', secretary: '', seat: '', companyNumber: '', people: [{ name: 'Ada Pommier', attendance: '', representedBy: '', shares: '' }] },
  urls: { create: '/finance/annual_minutes', accounts: '/finance/annual_accounts' },
}

const type = (label: string | RegExp, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } })

describe('AnnualMinutesForm', () => {
  afterEach(() => vi.restoreAllMocks())

  it('dit une convocation trop courte et une réunion trop tardive', () => {
    renderPage(AnnualMinutesForm, props)
    type(/Date de la réunion/, '2026-07-04')
    type(/Convocation envoyée/, '2026-07-01')

    expect(screen.getByText(/3 jours seulement : il en faut 15/)).toBeTruthy()
    expect(screen.getByText(/délai légal de six mois s’arrête le 30 juin 2026/)).toBeTruthy()
  })

  it('envoie la réunion et les personnes ajoutées', () => {
    const visit = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(AnnualMinutesForm, props)
    type(/Date de la réunion/, '2026-06-24')
    fireEvent.click(screen.getByRole('button', { name: 'Ajouter une personne' }))
    type('Administrateur·rice 2', 'Léo Prunier')
    fireEvent.click(screen.getByRole('button', { name: 'Préparer le PV' }))

    expect(visit).toHaveBeenCalledWith(
      '/finance/annual_minutes',
      {
        fiscal_year_id: '7',
        meeting: expect.objectContaining({ held_on: '2026-06-24', people: [expect.objectContaining({ name: 'Ada Pommier' }), expect.objectContaining({ name: 'Léo Prunier' })] }),
      },
      expect.anything(),
    )
  })

  it('compte les jours entre deux dates, rien tant qu’il en manque une', () => {
    expect(daysBetween('2026-03-20', '2026-04-04')).toBe(15)
    expect(daysBetween('', '2026-04-04')).toBeNull()
  })
})
