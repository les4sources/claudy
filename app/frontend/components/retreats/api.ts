import { useEffect, useMemo, useState } from 'react'

import type { ContactFields, Estimate, StayChoices } from './types'

export const FORM_PATH = '/reservation/mise-au-vert'

const csrf = () => document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? ''

// Le prix vient toujours du serveur (barème de Claudy), recalculé à chaque
// choix. L'ancien reste affiché, estompé, le temps que le nouveau arrive.
export function useEstimate<Price extends Estimate = Estimate>(path: string, choices: object, step: string, enabled: boolean) {
  const [estimate, setEstimate] = useState<Price | null>(null)
  const [state, setState] = useState<'loading' | 'ready' | 'failed'>('loading')
  const body = useMemo(() => JSON.stringify({ step, choices }), [step, choices])

  useEffect(() => {
    if (!enabled) return
    const abort = new AbortController()
    setState('loading')
    const timer = window.setTimeout(async () => {
      try {
        const response = await fetch(`${path}/prix`, {
          method: 'POST', body, signal: abort.signal, credentials: 'same-origin',
          headers: { 'Content-Type': 'application/json', Accept: 'application/json', 'X-CSRF-Token': csrf() },
        })
        if (!response.ok) throw new Error(String(response.status))
        setEstimate(await response.json())
        setState('ready')
      } catch {
        if (!abort.signal.aborted) setState('failed')
      }
    }, 200)
    return () => {
      window.clearTimeout(timer)
      abort.abort()
    }
  }, [path, body, enabled])

  return { estimate, state }
}

export type VatStatus = 'valid' | 'invalid' | 'unavailable' | 'format' | 'not_applicable'

export async function checkVat(path: string, number: string, country: string): Promise<{ status: VatStatus; number: string }> {
  try {
    const response = await fetch(`${path}/tva?${new URLSearchParams({ number, country })}`, { headers: { Accept: 'application/json' } })
    if (!response.ok) throw new Error(String(response.status))
    return { number, ...(await response.json()) }
  } catch {
    return { status: 'unavailable', number }
  }
}

// La saisie survit à un rechargement et au bouton Précédent, dans cet onglet
// seulement ; elle disparaît une fois la demande envoyée. Chaque formulaire a sa clé.
// `quote` : le devis d'où vient la saisie, s'il y en a un.
type Saved<Stay, Contact> = { stay: Stay; contact: Contact; quote: string | null }

export function formStorage<Stay, Contact>(key: string) {
  return {
    load(): Partial<Saved<Stay, Contact>> {
      try {
        return JSON.parse(window.sessionStorage.getItem(key) ?? '{}') as Partial<Saved<Stay, Contact>>
      } catch {
        return {}
      }
    },
    save(state: Saved<Stay, Contact>) {
      try {
        window.sessionStorage.setItem(key, JSON.stringify(state))
      } catch {
        // Stockage refusé (navigation privée) : on garde la saisie en mémoire.
      }
    },
    clear() {
      try {
        window.sessionStorage.removeItem(key)
      } catch {
        // Rien à effacer.
      }
    },
  }
}

export const storage = formStorage<StayChoices, ContactFields>('mise-au-vert')

// Rails garde les choix d'un devis à plat ; la page sépare le séjour des coordonnées.
export function splitQuote<Stay, Contact extends object>(quote: string, choices: object, emptyContact: Contact) {
  const isContact = ([key]: [string, unknown]) => key in emptyContact
  const given = Object.entries(choices).filter(([, value]) => value !== null)
  return {
    quote,
    contact: Object.fromEntries(given.filter(isContact)) as Contact,
    stay: Object.fromEntries(given.filter((entry) => !isContact(entry))) as Stay,
  }
}

// Rails nomme ses champs en snake_case (`billing_vat`), la page en camelCase.
export const camelKeys = (errors: Record<string, string> = {}) =>
  Object.fromEntries(Object.entries(errors).map(([key, message]) => [key.replace(/_(\w)/g, (_, letter: string) => letter.toUpperCase()), message]))
