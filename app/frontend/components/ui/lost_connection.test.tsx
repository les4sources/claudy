import { router } from '@inertiajs/react'
import { act, fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, describe, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { sendVisit } from '../../utils/visits'
import { ActionButton } from './Button'
import { PageFrame } from './PageFrame'

const emit = (name: string, detail: unknown) => {
  const event = new CustomEvent(`inertia:${name}`, { detail, cancelable: true })
  act(() => void document.dispatchEvent(event))
  return event
}
const visit = (method: string, extra = {}) => ({ method, url: new URL('http://localhost/stays'), async: false, prefetch: false, showProgress: true, ...extra })
const cut = (sent: ReturnType<typeof visit>) => {
  emit('start', { visit: sent })
  const event = emit('networkError', { error: Object.assign(new Error('Network error'), { url: 'http://localhost/stays' }) })
  emit('finish', { visit: sent })
  return event
}
const Page = () => (
  <PageFrame>
    <p>La page</p>
  </PageFrame>
)

afterEach(() => vi.restoreAllMocks())

describe('Connexion coupée', () => {
  it('le dit après un envoi, sans proposer de le renvoyer tout seul', () => {
    renderPage(Page, {}, undefined, { notice: 'C’est enregistré.' })
    expect(cut(visit('post')).defaultPrevented).toBe(true)
    expect(screen.getByRole('alert').textContent).toContain('rien ne confirme que c’est enregistré')
    expect(screen.queryByRole('button', { name: 'Réessayer' })).toBeNull()
    expect(screen.queryByText('C’est enregistré.')).toBeNull()
    emit('start', { visit: visit('post') })
    expect(screen.queryByRole('alert')).toBeNull()
  })

  it('propose de relancer une page, et se tait pour un préchargement', () => {
    const again = vi.spyOn(router, 'visit').mockImplementation(() => undefined as never)
    renderPage(Page, {})
    cut(visit('get', { prefetch: true }))
    expect(screen.queryByRole('alert')).toBeNull()
    cut(visit('get'))
    fireEvent.click(screen.getByRole('button', { name: 'Réessayer' }))
    expect(again).toHaveBeenCalledOnce()
  })

  it('garde la question ouverte tant que Rails n’a pas répondu', () => {
    const sent = vi.spyOn(router, 'visit').mockImplementation(() => undefined as never)
    render(
      <ActionButton href="/x" confirm={{ title: 'Annuler ce séjour ?', confirmLabel: 'Annuler le séjour' }}>
        Annuler…
      </ActionButton>,
    )
    fireEvent.click(screen.getByRole('button', { name: 'Annuler…' }))
    expect(screen.getByRole('button', { name: 'Ne rien changer' })).toBeTruthy()
    fireEvent.click(screen.getByRole('button', { name: 'Annuler le séjour' }))
    const options = sent.mock.calls[0][1]!
    act(() => options.onFinish?.({} as never))
    expect(screen.getByText('Annuler ce séjour ?')).toBeTruthy()
    act(() => void options.onSuccess?.({} as never))
    expect(screen.queryByText('Annuler ce séjour ?')).toBeNull()
  })
})

describe('sendVisit', () => {
  const answer = (act: (options: Record<string, (value: unknown) => void>) => void) =>
    vi.spyOn(router, 'visit').mockImplementation(((_url: string, options: never) => act(options)) as never)

  it('aboutit quand Rails dit oui, échoue sinon', async () => {
    answer((o) => (o.onSuccess({ flash: {} }), o.onFinish({})))
    await expect(sendVisit('post', '/x')).resolves.toBeUndefined()
    answer((o) => o.onFinish({}))
    await expect(sendVisit('post', '/x')).rejects.toThrow()
    answer((o) => (o.onSuccess({ flash: { alert: 'Refusé' } }), o.onFinish({})))
    await waitFor(() => expect(sendVisit('post', '/x')).rejects.toThrow())
  })
})
