import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { GatheringFormProps } from '../../components/gatherings/GatheringForm'
import { renderPage } from '../../test/render_page'
import Edit from './edit'
import New from './new'

const blank: GatheringFormProps = {
  gathering: { name: '', gatheringCategoryId: '', location: '', startsAtDate: '', startsAtTime: '', endsAtDate: '', endsAtTime: '', teamIds: [], notesHtml: '' },
  title: null,
  categories: [
    { value: '1', label: 'Conseil', color: '#047857', startsAt: '09:00', minutes: 180 },
    { value: '2', label: 'Chantier', color: '#b45309', startsAt: '08:30', minutes: 480 },
  ],
  teams: [{ value: '4', label: 'Potager' }],
  editor: { directUploadUrl: '/up', blobUrlTemplate: '/blob/:signed_id/:filename' },
  urls: { index: '/gatherings', show: null, submit: '/gatherings' },
}

const fill = (label: string, value: string) => fireEvent.change(screen.getByLabelText(label), { target: { value } })
const value = (label: string) => (screen.getByLabelText(label) as HTMLInputElement).value
const pick = (label: string) => fireEvent.click(screen.getByLabelText(label))

afterEach(() => vi.restoreAllMocks())

describe('Prévoir un rassemblement', () => {
  it('prend les horaires habituels du type, et la fin suit le jour du début', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, blank)
    pick('Conseil')
    fill('Du', '2027-02-10')
    expect([value('À partir de'), value('Au'), value('Jusqu’à')]).toEqual(['09:00', '2027-02-10', '12:00'])

    pick('Potager')
    fireEvent.click(screen.getByRole('button', { name: 'Prévoir le rassemblement' }))
    expect(post.mock.calls[0][1]).toMatchObject({
      gathering: { gathering_category_id: '1', starts_at_date: '2027-02-10', starts_at_time: '09:00', ends_at_date: '2027-02-10', ends_at_time: '12:00', team_ids: ['4'] },
    })
  })

  it('n’envoie rien tant que la fin précède le début', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, blank)
    pick('Conseil')
    fill('Du', '2027-02-10')
    fill('Au', '2027-02-09')
    fireEvent.click(screen.getByRole('button', { name: 'Prévoir le rassemblement' }))

    expect(post).not.toHaveBeenCalled()
    expect(screen.getAllByText(/La fin vient après le début/).length).toBeGreaterThan(0)
  })

  it('garde les horaires d’un rassemblement déjà posé quand on change son type', () => {
    renderPage(Edit, {
      ...blank,
      gathering: { ...blank.gathering, gatheringCategoryId: '1', startsAtDate: '2027-02-10', startsAtTime: '10:15', endsAtDate: '2027-02-10', endsAtTime: '11:00' },
      title: 'Conseil du 10 février 2027',
      urls: { index: '/gatherings', show: '/gatherings/7', submit: '/gatherings/7' },
    })
    pick('Chantier')

    expect([value('À partir de'), value('Jusqu’à')]).toEqual(['10:15', '11:00'])
  })
})
