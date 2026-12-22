import { useEffect, useMemo, useState } from 'react'

import type { ContactFields, Estimate, StayChoices } from './types'

export const FORM_PATH = '/reservation/mise-au-vert'

const csrf = () => document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content ?? ''

// Le prix vient toujours du serveur (barème de Claudy), recalculé à chaque
// choix. L'ancien reste affiché, estompé, le temps que le nouveau arrive.
export function useEstimate(choices: StayChoices, step: string, enabled: boolean) {
  const [estimate, setEstimate] = useState<Estimate | null>(null)
  const [state, setState] = useState<'loading' | 'ready' | 'failed'>('loading')
  const body = useMemo(() => JSON.stringify({ step, choices }), [step, choices])

  useEffect(() => {
    if (!enabled) return
    const abort = new AbortController()
    setState('loading')
    const timer = window.setTimeout(async () => {
      try {
        const response = await fetch(`${FORM_PATH}/prix`, {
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
  }, [body, enabled])

  return { estimate, state }
}

export type VatStatus = 'valid' | 'invalid' | 'unavailable' | 'format' | 'not_applicable'

export async function checkVat(number: string, country: string): Promise<{ status: VatStatus; number: string }> {
  try {
    const response = await fetch(`${FORM_PATH}/tva?${new URLSearchParams({ number, country })}`, { headers: { Accept: 'application/json' } })
    if (!response.ok) throw new Error(String(response.status))
    return { number, ...(await response.json()) }
  } catch {
    return { status: 'unavailable', number }
  }
}

// La saisie survit à un rechargement et au bouton Précédent, dans cet onglet
// seulement ; elle disparaît une fois la demande envoyée.
const KEY = 'mise-au-vert'
// `quote` : le devis d'où vient la saisie, s'il y en a un.
type Saved = { stay: StayChoices; contact: ContactFields; quote: string | null }

export function loadSaved(): Partial<Saved> {
  try {
    return JSON.parse(window.sessionStorage.getItem(KEY) ?? '{}') as Partial<Saved>
  } catch {
    return {}
  }
}

export function save(state: Saved) {
  try {
    window.sessionStorage.setItem(KEY, JSON.stringify(state))
  } catch {
    // Stockage refusé (navigation privée) : on garde la saisie en mémoire.
  }
}

export function clearSaved() {
  try {
    window.sessionStorage.removeItem(KEY)
  } catch {
    // Rien à effacer.
  }
}
