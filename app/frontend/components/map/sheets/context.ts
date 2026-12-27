import { createContext, useContext, useState, type ChangeEvent } from 'react'

import type { MapView } from '../shell/types'
import { explain, type Method } from './api'
import type { Answer, Values } from './types'

type SheetContext = {
  view: MapView
  message: string | null
  // Un geste sur la fiche : la réponse met la fiche et la carte à jour.
  send: (url: string, method: Method, data?: object | FormData) => Promise<Answer & { ok: boolean }>
}

const Context = createContext<SheetContext | null>(null)
export const SheetProvider = Context.Provider

export function useSheet(): SheetContext {
  const context = useContext(Context)
  if (!context) throw new Error('useSheet : hors d’une fiche de la carte')
  return context
}

// Les gestes d'UN formulaire de la fiche : ses erreurs et son bouton qui tourne
// lui appartiennent, les autres formulaires gardent leur saisie.
export function useGesture() {
  const { send } = useSheet()
  const [errors, setErrors] = useState<string[]>([])
  const [busy, setBusy] = useState(false)

  // `data` en fonction : ce qui doit partir avant (les photos) ; ses erreurs se disent ici.
  async function run(url: string, method: Method, data?: object | FormData | (() => Promise<object | FormData>)): Promise<Answer | null> {
    if (busy) return null
    setBusy(true)
    setErrors([])
    try {
      const answer = await send(url, method, typeof data === 'function' ? await data() : data)
      if (answer.ok) return answer
      setErrors(answer.errors ?? ['L’enregistrement a échoué. Réessaie.'])
    } catch (error) {
      setErrors([explain(error)])
    } finally {
      setBusy(false)
    }
    return null
  }

  return { errors, busy, run }
}

// La saisie d'un formulaire. Elle ne suit PAS la fiche : ajouter une tâche ou
// une note à côté ne doit rien effacer. `reset` après son propre enregistrement.
export function useValues(start: Values) {
  const [values, setValues] = useState(start)
  const set = (name: string) => (value: string) => setValues((now) => ({ ...now, [name]: value }))
  return {
    values,
    set,
    reset: setValues,
    field: (name: string) => ({
      value: values[name],
      onChange: (event: ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) => set(name)(event.target.value),
    }),
  }
}
