import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { ExperienceFormData } from '../../components/experiences/ExperienceForm'
import { renderPage } from '../../test/render_page'
import New from './new'

const form: ExperienceFormData = {
  experience: {
    id: null, name: '', summary: '', descriptionHtml: '', photoUrl: null, fixedPriceCents: 0, priceCents: null, minimumPriceCents: null,
    minParticipants: '', maxParticipants: '', duration: '', durationHours: '', teamId: '', carrierHourlyRateCents: null, carrierHumanIds: [], slug: '',
  },
  publishedPath: null,
  people: [{ id: 3, name: 'Camille Renard', initials: 'CR', tone: 'o', photoUrl: null, account: false }],
  teams: [],
  generalHourlyCents: 4000,
  editor: { directUploadUrl: '/up', blobUrlTemplate: '/blob/:signed_id/:filename' },
  urls: { submit: '/experiences', back: '/experiences', index: '/experiences' },
}

const fill = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } })
const submit = () => fireEvent.click(screen.getByRole('button', { name: 'Ajouter l’activité' }))

afterEach(() => vi.restoreAllMocks())

describe('Nouvelle activité', () => {
  it('dit ce qui manque avant d’envoyer', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, form)
    fill('Prix par participant', 'dix')
    submit()

    expect(post).not.toHaveBeenCalled()
    expect(screen.getByText('4 champs sont à revoir')).toBeTruthy()
  })

  it('envoie les montants et les heures à virgule comme Rails les attend', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, form)
    fill('Nom de l’activité', 'Cueillette')
    fill('Prix par participant', '7,50')
    fill('Participants, au moins', '2')
    fill('Durée en heures', '2,5')
    fireEvent.click(screen.getByRole('button', { name: 'Camille Renard' }))
    expect(screen.getByText(/Compte à créer pour Camille Renard/)).toBeTruthy()
    submit()

    expect(post.mock.calls[0][1]).toMatchObject({
      experience: { name: 'Cueillette', fixed_price: '0.00', price: '7.50', minimum_price: '', duration_hours: '2.5', carrier_human_ids: [3] },
    })
  })
})
