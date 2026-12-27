import { router } from '@inertiajs/react'
import { fireEvent, screen, waitFor, within } from '@testing-library/react'
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import * as nativeForm from '../../utils/native_form'
import { shell as base } from './fixtures'
import { Shell } from './Shell'
import type { SearchResults } from './types'

const Page = () => (
  <Shell>
    <p>L’écran</p>
  </Shell>
)
const open = (shell = base) => renderPage(Page, { shell, currentUser: null })
const side = () => within(document.querySelector<HTMLElement>('.ui-side')!)
const visit = vi.fn()

beforeEach(() => void vi.spyOn(router, 'visit').mockImplementation(visit))
afterEach(() => {
  visit.mockReset()
  vi.restoreAllMocks()
  vi.unstubAllGlobals()
})

describe('Shell', () => {
  it('pose la barre, les onglets de section et l’écran', () => {
    open()
    expect(screen.getByRole('main').textContent).toContain('L’écran')
    expect(side().getByRole('link', { name: /Accueil/ }).getAttribute('aria-current')).toBe('page')
    expect(side().getByLabelText('3 à traiter')).toBeTruthy()
    const bar = within(document.getElementById('subnav-home')!)
    expect(bar.getByRole('link', { name: /Séjours/ }).getAttribute('aria-current')).toBe('page')
  })

  it('ne montre que l’écran à qui n’est pas connecté', () => {
    renderPage(Page, { shell: null, currentUser: null })
    expect(screen.getByText('L’écran')).toBeTruthy()
    expect(document.querySelector('.ui-side')).toBeNull()
  })

  it('change d’écran sans recharger, sauf ⌘ + clic et hors ligne', () => {
    open()
    const link = side().getByRole('link', { name: 'Cycles' })
    fireEvent.click(link)
    expect(visit).toHaveBeenCalledWith('/organisation')

    visit.mockClear()
    link.addEventListener('click', (event) => event.preventDefault(), { once: true })
    fireEvent.click(link, { metaKey: true })
    vi.spyOn(navigator, 'onLine', 'get').mockReturnValue(false)
    document.addEventListener('click', (event) => event.preventDefault(), { once: true })
    fireEvent.click(link)
    expect(visit).not.toHaveBeenCalled()
  })

  it('dit l’entrée survolée, mais pas le nom quand le menu du compte est ouvert', () => {
    open()
    fireEvent.mouseOver(side().getByRole('link', { name: /Accueil/ }))
    expect(screen.getByRole('tooltip').textContent).toBe('Accueil · 3 à traiter')

    const account = side().getByText('Camille Renard').closest('summary')!
    fireEvent.mouseOver(account)
    expect(screen.getByRole('tooltip').textContent).toBe('Camille Renard')
    fireEvent.click(account)
    expect(screen.queryByRole('tooltip')).toBeNull()
    account.parentElement!.setAttribute('open', '')
    fireEvent.mouseOver(account)
    expect(screen.queryByRole('tooltip')).toBeNull()
  })

  it('déconnecte par un vrai formulaire', () => {
    const submit = vi.spyOn(nativeForm, 'submitNativeForm').mockImplementation(() => undefined)
    open()
    fireEvent.click(side().getByText('Me déconnecter'))
    expect(submit).toHaveBeenCalledWith('/users/sign_out', 'delete')
  })

  it('ouvre un menu de section, et le ferme à Échap', () => {
    open()
    const button = screen.getByRole('button', { name: 'Banque' })
    fireEvent.click(button)
    expect(screen.getByText('Les fichiers CODA.')).toBeTruthy()
    fireEvent.keyDown(button, { key: 'Escape' })
    expect(screen.queryByText('Les fichiers CODA.')).toBeNull()
  })

  it('range dans « Plus » ce qui n’a pas d’onglet sur téléphone', () => {
    open()
    fireEvent.click(within(document.querySelector<HTMLElement>('.ui-tabbar')!).getByRole('button', { name: 'Plus' }))
    const sheet = within(screen.getByRole('dialog', { name: 'Plus' }))
    expect(sheet.getByRole('link', { name: 'Paramètres' })).toBeTruthy()
    expect(sheet.queryByRole('link', { name: 'Aujourd’hui' })).toBeNull()
    fireEvent.click(sheet.getByRole('link', { name: 'Cycles' }))
    expect(screen.queryByRole('dialog')).toBeNull()
  })

  it('prend toute la hauteur pour la carte, sans pied de page', () => {
    open({ ...base, fullScreen: true })
    expect(document.body.classList.contains('ui-v2-map')).toBe(true)
    expect(screen.queryByText('open source')).toBeNull()
  })
})

describe('Palette ⌘K', () => {
  const results: SearchResults = {
    groups: [{ label: 'Écrans', items: [
      { label: [['Sé', true], ['jours', false]], hint: 'Accueil', url: '/stays', icon: 'bed' },
      { label: [['Les Scouts', false]], hint: null, url: '/stays/12', number: '#12', status: { kind: 'ok', label: 'Confirmé' } },
    ] }],
    empty: null,
  }
  const answers = vi.fn((_url: URL) => Promise.resolve(new Response(JSON.stringify(results), { status: 200 })))
  const field = () => screen.getByRole('combobox', { name: 'Chercher' })

  beforeEach(() => {
    answers.mockClear()
    vi.stubGlobal('fetch', answers)
    open()
    fireEvent.keyDown(window, { key: 'k', metaKey: true })
  })

  it('cherche, se parcourt au clavier et ouvre le résultat choisi', async () => {
    await screen.findByRole('option', { name: /Accueil/ })
    fireEvent.change(field(), { target: { value: 'sco' } })
    await waitFor(() => expect(answers.mock.lastCall?.[0].searchParams.get('q')).toBe('sco'))
    fireEvent.keyDown(field(), { key: 'ArrowDown' })
    expect(screen.getByRole('option', { name: /Les Scouts/ }).getAttribute('aria-selected')).toBe('true')
    fireEvent.keyDown(field(), { key: 'Enter' })
    expect(visit).toHaveBeenCalledWith('/stays/12')
    expect(screen.queryByRole('combobox')).toBeNull()
  })

  it('le dit quand la recherche ne répond pas, et ⌘K la referme', async () => {
    answers.mockRejectedValueOnce(new Error('réseau'))
    fireEvent.change(field(), { target: { value: 'x' } })
    expect(await screen.findByText(/ne répond pas/)).toBeTruthy()
    fireEvent.keyDown(window, { key: 'k', ctrlKey: true })
    expect(screen.queryByRole('combobox')).toBeNull()
  })
})
