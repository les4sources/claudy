import { router } from '@inertiajs/react'
import { fireEvent, screen, within } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import type { Person, Point } from '../../components/gatherings/types'
import { renderPage } from '../../test/render_page'
import Show, { type Props } from './show'

const malau: Person = { id: 1, name: 'Malau Hulet', initials: 'MH', tone: 'o', photoUrl: null }

const point = (id: number, title: string, done = false, extra: Partial<Point> = {}): Point => ({
  id,
  title,
  done,
  carrier: null,
  author: null,
  descriptionHtml: null,
  attachments: [],
  noteHtml: null,
  earlierNotes: [],
  urls: {
    update: `/gatherings/131/agenda_items/${id}`,
    toggle: `/gatherings/131/agenda_items/${id}/toggle_completed`,
    move: `/gatherings/131/agenda_items/${id}/move`,
    note: `/gatherings/131/agenda_items/${id}/note`,
    newDecision: `/decisions/new?agenda_item_id=${id}`,
  },
  ...extra,
})

const props: Props = {
  gathering: {
    id: 131,
    title: 'Popup Day',
    category: 'Popup Day',
    status: { kind: 'pre', label: 'En cours' },
    when: 'Ce jeudi de 9 h à 12 h',
    dayLine: 'jeudi 17 décembre 2026',
    timeLine: '9 h → 12 h',
    startsAt: '2026-12-17T09:00:00+01:00',
    endsAt: '2026-12-17T12:00:00+01:00',
    location: 'La Grange',
    teams: [],
    nextOfCategory: { title: 'Popup Day', url: '/gatherings/140' },
  },
  options: { agenda: true, decisions: true, actions: true, notes: true, report: true },
  lists: [
    { key: 'atelier', label: 'Atelier', hint: 'On construit ensemble', items: [] },
    {
      key: 'informations',
      label: 'Informations',
      hint: 'On partage, on ne débat pas',
      items: [
        point(1, 'Tour de météo', true),
        point(2, 'Nouvelles du potager', false, {
          carrier: malau,
          descriptionHtml: '<p>Les semis de fèves sont levés.</p>',
          attachments: [{ id: 9, name: 'plan-potager.pdf', size: '120 Ko', url: '/rails/active_storage/blobs/x/plan-potager.pdf' }],
        }),
      ],
    },
    { key: 'triage', label: 'Triages', hint: 'On décide qui s’en occupe et quand', items: [] },
    { key: 'decisions', label: 'Décisions', hint: 'On tranche ensemble', items: [point(3, 'Budget 2027')] },
  ],
  postponedNotes: [],
  futureGatherings: [{ id: 140, label: 'Jeudi 14 janvier' }],
  actions: [
    {
      id: 7,
      label: 'Commander les plants',
      done: false,
      assignees: [malau],
      urls: { update: '/gatherings/131/gathering_actions/7', toggle: '/gatherings/131/gathering_actions/7/toggle' },
    },
  ],
  decisions: [],
  notesHtml: null,
  reportHtml: null,
  comments: [],
  people: [malau],
  actionPeople: [malau],
  editor: { directUploadUrl: '/rails/active_storage/direct_uploads', blobUrlTemplate: '/blobs/:signed_id/:filename' },
  urls: {
    index: '/gatherings',
    edit: '/gatherings/131/edit',
    destroy: '/gatherings/131',
    agenda: '/sourciers/agenda',
    category: '/gathering_categories/2/edit',
    createPoint: '/gatherings/131/agenda_items',
    reorder: '/gatherings/131/agenda_items/reorder',
    createAction: '/gatherings/131/gathering_actions',
    createDecision: '/decisions',
    newDecision: '/decisions/new?gathering_id=131',
    updateNotes: '/gatherings/131/update_notes',
    updateReport: '/gatherings/131/update_report',
    comments: '/comments',
  },
}

afterEach(() => vi.restoreAllMocks())

describe('Page d’un rassemblement', () => {
  it('dit l’essentiel en tête : quand, statut, où en est l’ordre du jour', () => {
    renderPage(Show, props)

    expect(screen.getByRole('heading', { level: 1, name: 'Popup Day' })).toBeTruthy()
    expect(screen.getByText('En cours')).toBeTruthy()
    expect(screen.getByText('1 point traité sur 3, on en est aux informations.')).toBeTruthy()
    expect(screen.getByRole('button', { name: 'Reprendre la réunion' })).toBeTruthy()
    expect(screen.getByRole('tab', { name: /Ordre du jour/ }).getAttribute('aria-selected')).toBe('true')
  })

  it('replie un temps vide et ouvre un point au clic', () => {
    renderPage(Show, props)

    expect(screen.getAllByText('· aucun point')).toHaveLength(2)
    expect(screen.getByText('On partage, on ne débat pas')).toBeTruthy()
    const row = screen.getByRole('button', { name: /^Nouvelles du potager/ })
    expect(row.getAttribute('aria-expanded')).toBe('false')
    fireEvent.click(row)
    expect(row.getAttribute('aria-expanded')).toBe('true')
    expect(screen.getByText('Les semis de fèves sont levés.')).toBeTruthy()
    const file = screen.getByRole('link', { name: /plan-potager\.pdf/ })
    expect(file.getAttribute('href')).toBe('/rails/active_storage/blobs/x/plan-potager.pdf')
    expect(file.getAttribute('target')).toBe('_blank')
  })

  it('coche un point en un geste, sans quitter la page', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Show, props)

    const budget = screen.getAllByRole('button', { pressed: false }).find((b) => /Budget 2027/.test(b.getAttribute('aria-label') ?? ''))
    expect(budget).toBeTruthy()
    fireEvent.click(budget!)
    expect(patch).toHaveBeenCalledWith('/gatherings/131/agenda_items/3/toggle_completed', {}, expect.anything())
  })

  it('monte l’éditeur des notes avec les styles de contenu de Lexxy (listes, titres)', () => {
    const { container } = renderPage(Show, props)

    fireEvent.click(screen.getByRole('tab', { name: 'Notes partagées' }))
    const editor = container.querySelector('lexxy-editor')
    expect(editor?.classList.contains('lexxy-content')).toBe(true)
  })

  it('choisit le porteur d’un point d’un clic', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Show, props)

    const budget = screen.getAllByRole('listitem').find((li) => li.textContent?.includes('Budget 2027'))!
    fireEvent.click(within(budget).getByRole('button', { name: /Qui le porte/ }))
    fireEvent.change(within(budget).getByRole('searchbox', { name: 'Chercher qui porte ce point' }), {
      target: { value: 'malau' },
    })
    fireEvent.click(within(budget).getByRole('option', { name: /Malau Hulet/ }))

    expect(patch).toHaveBeenCalledWith(
      '/gatherings/131/agenda_items/3',
      { agenda_item: { carrier_id: 1 } },
      expect.anything(),
    )
  })

  it('garde les actions visibles dans le rail', () => {
    renderPage(Show, props)

    expect(screen.getByText('Commander les plants')).toBeTruthy()
    expect(screen.getByText('La Grange')).toBeTruthy()
  })

  it('ouvre le mode réunion sur le premier point pas encore traité', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    renderPage(Show, props)

    fireEvent.click(screen.getByRole('button', { name: 'Reprendre la réunion' }))
    const dialog = screen.getByRole('dialog', { name: 'Mode réunion : Popup Day' })
    expect(within(dialog).getByText('Point 2 sur 3')).toBeTruthy()
    expect(within(dialog).getByRole('heading', { level: 1, name: 'Nouvelles du potager' })).toBeTruthy()

    fireEvent.click(within(dialog).getByRole('button', { name: 'Traité, point suivant' }))
    expect(patch).toHaveBeenCalledWith('/gatherings/131/agenda_items/2/toggle_completed', {}, expect.anything())
    expect(within(dialog).getByRole('heading', { level: 1, name: 'Budget 2027' })).toBeTruthy()

    fireEvent.click(within(dialog).getByRole('button', { name: 'Quitter le mode réunion' }))
    expect(screen.queryByRole('dialog')).toBeNull()
  })

  it('range les actions dans un tiroir en bas du mode réunion, à cocher, modifier ou supprimer', () => {
    const patch = vi.spyOn(router, 'patch').mockImplementation(() => {})
    const del = vi.spyOn(router, 'delete').mockImplementation(() => {})
    renderPage(Show, props)

    fireEvent.click(screen.getByRole('button', { name: 'Reprendre la réunion' }))
    const drawer = screen.getByRole('region', { name: 'Actions du rassemblement' })
    const bar = within(drawer).getByRole('button', { expanded: false })
    expect(bar.textContent).toContain('1 à faire')
    fireEvent.click(bar)

    expect(within(drawer).getByText('Commander les plants')).toBeTruthy()
    fireEvent.click(within(drawer).getByRole('button', { name: 'Modifier' }))
    fireEvent.change(within(drawer).getByRole('textbox'), { target: { value: 'Commander les plants de fèves' } })
    fireEvent.click(within(drawer).getByRole('button', { name: 'Enregistrer' }))
    expect(patch).toHaveBeenCalledWith(
      '/gatherings/131/gathering_actions/7',
      { gathering_action: { label: 'Commander les plants de fèves', human_ids: [1] } },
      expect.anything(),
    )

    fireEvent.click(within(drawer).getByRole('button', { name: 'Annuler' }))
    fireEvent.click(within(drawer).getByRole('button', { name: 'Supprimer « Commander les plants »' }))
    expect(del).not.toHaveBeenCalled()
    fireEvent.click(within(drawer).getByRole('button', { name: 'Confirmer la suppression de « Commander les plants »' }))
    expect(del).toHaveBeenCalledWith('/gatherings/131/gathering_actions/7', expect.anything())
  })

  it('ne montre que les sections activées par le type de rassemblement', () => {
    renderPage(Show, {
      ...props,
      options: { agenda: false, decisions: false, actions: true, notes: true, report: false },
      lists: [],
    })

    expect(screen.queryByRole('tab', { name: /Ordre du jour/ })).toBeNull()
    expect(screen.queryByRole('tab', { name: 'Compte-rendu' })).toBeNull()
    expect(screen.getByRole('tab', { name: 'Notes partagées' }).getAttribute('aria-selected')).toBe('true')
    expect(screen.queryByRole('button', { name: /réunion/ })).toBeNull()
  })

  it('propose de choisir les options quand aucune n’est activée', () => {
    renderPage(Show, {
      ...props,
      options: { agenda: false, decisions: false, actions: false, notes: false, report: false },
      lists: [],
      actions: [],
    })

    expect(screen.getByText(/Aucune option n’est activée/)).toBeTruthy()
    expect(screen.getByRole('link', { name: 'Choisir ses options' }).getAttribute('href')).toBe(
      '/gathering_categories/2/edit',
    )
  })
})
