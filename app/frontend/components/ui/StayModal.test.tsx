import { router } from '@inertiajs/react'
import { createEvent, fireEvent, screen, waitFor } from '@testing-library/react'
import { afterEach, beforeEach, expect, it, vi } from 'vitest'

import { renderPage } from '../../test/render_page'
import { OPEN_STAY, openStayRow, StayModal } from './StayModal'

const Page = () => (
  <StayModal>
    <a href="/stays/12" {...OPEN_STAY}>
      Les Scouts
    </a>
    <table>
      <tbody>
        <tr {...openStayRow('/stays/13')}>
          <td>La ligne</td>
          <td>
            <a href="/customers/1">Le client</a>
          </td>
        </tr>
      </tbody>
    </table>
  </StayModal>
)
const request = vi.fn(() => new Promise<Response>(() => undefined))
const panel = () => screen.queryByRole('dialog', { name: 'Fiche du séjour' })
const asked = () => waitFor(() => expect(request).toHaveBeenCalled()).then(() => (request.mock.calls as unknown[][])[0][0])

beforeEach(() => vi.stubGlobal('fetch', request))
afterEach(() => {
  request.mockClear()
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

it('ouvre la fiche au clic, la ferme à Échap, et laisse ⌘ + clic au navigateur', async () => {
  renderPage(Page, {})
  const link = screen.getByRole('link', { name: 'Les Scouts' })
  const apart = createEvent.click(link, { metaKey: true })
  fireEvent(link, apart)
  expect(apart.defaultPrevented).toBe(false)
  expect(panel()).toBeNull()

  fireEvent.click(link)
  expect(panel()).toBeTruthy()
  expect(await asked()).toBe('/stays/12')
  fireEvent.keyDown(panel()!, { key: 'Escape' })
  expect(panel()).toBeNull()
})

it('ouvre la fiche depuis la ligne, sauf sur un lien posé dedans', async () => {
  renderPage(Page, {})
  fireEvent.click(screen.getByRole('link', { name: 'Le client' }))
  expect(panel()).toBeNull()
  fireEvent.click(screen.getByText('La ligne'))
  expect(await asked()).toBe('/stays/13')
})

it('rouvre la fiche au retour d’un formulaire, et le retire de l’adresse', async () => {
  const replace = vi.spyOn(router, 'replace').mockImplementation(() => undefined as never)
  window.history.replaceState(null, '', '/stays?page=2&open_stay=14')
  renderPage(Page, {})
  expect(await asked()).toBe('/stays/14')
  await waitFor(() => expect(replace).toHaveBeenCalledWith(expect.objectContaining({ url: '/stays?page=2' })))
})
