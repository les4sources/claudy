// Les gestes de la fiche séjour. Elle vit sur sa page (Inertia) ET dans un
// panneau posé sur des écrans qui n'en sont pas : elle parle donc à Rails en
// JSON, sans passer par Inertia. Chaque geste renvoie la fiche entière à jour
// et son message (`StaySheetResponse`).
import { createContext, useCallback, useContext, useRef, useState } from 'react'

import type { Sheet } from './types'

export type Method = 'post' | 'patch' | 'delete'
export type Message = { text: string; tone: 'ok' | 'no' }

const LOST = 'La connexion a coupé : rien n’a été enregistré. Réessaie.'
const EXPIRED = 'Ta session a expiré. Recharge la page pour te reconnecter.'

export async function fetchJson<T>(url: string, method: 'get' | Method = 'get', data?: object): Promise<{ status: number; body: T }> {
  const token = document.querySelector<HTMLMetaElement>('meta[name="csrf-token"]')?.content
  const response = await fetch(url, {
    method: method.toUpperCase(),
    credentials: 'same-origin',
    headers: {
      Accept: 'application/json',
      ...(method !== 'get' && { 'Content-Type': 'application/json', ...(token && { 'X-CSRF-Token': token }) }),
    },
    body: method === 'get' ? undefined : JSON.stringify(data ?? {}),
  })
  if (response.status === 401) throw new Error(EXPIRED)
  if (!response.headers.get('content-type')?.includes('json')) {
    throw new Error(response.status === 403 ? 'Tu n’as pas accès à ce séjour.' : 'Claudy n’a pas pu répondre. Réessaie dans un instant.')
  }
  return { status: response.status, body: (await response.json()) as T }
}

// Une coupure (`TypeError` du navigateur) se dit autrement qu'un refus.
export const explain = (error: unknown) => (error instanceof TypeError ? LOST : (error as Error).message)

type Answer = { sheet: Sheet | null; notice: string | null; alert: string | null }

export type Gestures = {
  // Vrai quand Rails a accepté : un formulaire refusé garde sa saisie.
  act: (url: string, method: Method, data?: object) => Promise<boolean>
  // Le geste en cours (« patch /stays/1/… »), pour faire tourner SON bouton.
  busy: string | null
}

const Context = createContext<Gestures>({ act: async () => false, busy: null })
export const GesturesProvider = Context.Provider
export const useGestures = () => useContext(Context)

export const gestureKey = (url: string, method: Method, data?: object) => `${method} ${url} ${data ? JSON.stringify(data) : ''}`

export function useSheet(initial: Sheet) {
  const [sheet, setSheet] = useState(initial)
  const [message, setMessage] = useState<Message | null>(null)
  const [busy, setBusy] = useState<string | null>(null)
  const running = useRef(false)

  const act = useCallback(async (url: string, method: Method, data?: object) => {
    // Un geste à la fois : deux réponses croisées laisseraient la plus vieille.
    if (running.current) return false
    running.current = true
    setBusy(gestureKey(url, method, data))
    setMessage(null)
    try {
      const { status, body } = await fetchJson<Answer>(url, method, data)
      if (body.sheet) setSheet(body.sheet)
      const text = body.alert ?? body.notice
      if (text) setMessage({ text, tone: body.alert ? 'no' : 'ok' })
      return status < 400
    } catch (error) {
      setMessage({ text: explain(error), tone: 'no' })
      return false
    } finally {
      running.current = false
      setBusy(null)
    }
  }, [])

  return { sheet, setSheet, message, setMessage, gestures: { act, busy } }
}
