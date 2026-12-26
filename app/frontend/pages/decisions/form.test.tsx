import { router } from '@inertiajs/react'
import { fireEvent, screen } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { DecisionFormProps } from '../../components/decisions/DecisionForm'
import { renderPage } from '../../test/render_page'
import New from './new'

const props: DecisionFormProps = {
  decision: { title: '', summary: '', takenAt: '2026-12-10', bodyHtml: '', gatheringId: '7', agendaItemId: '3' },
  gatherings: [{ value: '7', label: 'Conseil du 10 décembre 2026' }],
  agendaItems: [{ value: '3', label: 'Chauffage' }],
  editor: { directUploadUrl: '/up', blobUrlTemplate: '/blob/:signed_id/:filename' },
  urls: { cycles: '/organisation', index: '/organisation/decisions', show: null, submit: '/decisions' },
}

const submit = () => fireEvent.click(screen.getByRole('button', { name: 'Consigner la décision' }))

afterEach(() => vi.restoreAllMocks())

describe('Consigner une décision', () => {
  it('demande un titre et une phrase', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, props)
    submit()

    expect(post).not.toHaveBeenCalled()
    expect(screen.getByText('2 champs sont à revoir')).toBeTruthy()
  })

  it('part avec son rassemblement et son point, et se dit formulaire complet', () => {
    const post = vi.spyOn(router, 'post').mockImplementation(() => {})
    renderPage(New, props)
    fireEvent.change(screen.getByLabelText('La décision'), { target: { value: 'Dix poules' } })
    fireEvent.change(screen.getByLabelText('En une phrase'), { target: { value: 'Pas plus.' } })
    submit()

    expect(post.mock.calls[0][1]).toMatchObject({
      full_form: true,
      decision: { title: 'Dix poules', summary: 'Pas plus.', taken_at: '2026-12-10', gathering_id: '7', agenda_item_id: '3' },
    })
  })
})
