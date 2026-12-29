import { router } from '@inertiajs/react'
import { useEffect, useState } from 'react'

export type OnDemandState = 'loading' | 'ready' | 'failed'

// Une donnée que Rails n'envoie qu'à la demande (`InertiaRails.optional`) :
// chargée à l'ouverture d'une fenêtre, sans toucher à l'adresse de la page.
export function useOnDemand(prop: string, param: string, id: number | null): OnDemandState {
  const [state, setState] = useState<OnDemandState>('loading')

  useEffect(() => {
    if (id === null) return
    setState('loading')
    let current = true
    const done = (next: OnDemandState) => () => {
      if (current) setState(next)
    }
    router.reload({ only: [prop], data: { [param]: id }, preserveUrl: true, onSuccess: done('ready'), onError: done('failed'), onNetworkError: done('failed') })
    return () => {
      current = false
    }
  }, [prop, param, id])

  return state
}
