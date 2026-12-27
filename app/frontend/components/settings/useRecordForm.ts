import type { RequestPayload } from '@inertiajs/core'
import { useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

type Values = Record<string, any>
type Errors = Record<string, string | undefined>
type TextKeys<T> = { [K in keyof T]: T[K] extends string ? K : never }[keyof T]

export type FieldsOf<T> = {
  data: T
  errors: Errors
  set: (change: Partial<T>) => void
  // `value`, `error` et `onChange` d'un champ texte.
  bind: (field: TextKeys<T>) => { value: string; error: string | undefined; onChange: (event: { target: { value: string } }) => void }
}

// Un formulaire de Paramètres : ses valeurs, ce qui manque avant d'envoyer
// (`check`, un message par champ) et ce que Rails attend (`payload`).
export function useRecordForm<T extends Values>({
  initial,
  check,
  payload,
  method,
  url,
}: {
  initial: T
  check?: (data: T) => Errors
  payload: (data: T) => RequestPayload
  method: 'post' | 'patch'
  url: string
}) {
  const form = useForm<Values>(initial)
  const data = form.data as T
  const errors = form.errors as Errors

  const set = (change: Partial<T>) => {
    form.setData((current: Values) => ({ ...current, ...change }))
    form.clearErrors(...Object.keys(change), 'base')
  }
  const bind: FieldsOf<T>['bind'] = (field) => ({
    value: data[field] as string,
    error: errors[field as string],
    onChange: (event) => set({ [field]: event.target.value } as Partial<T>),
  })

  // `extra` : ce qu'un second bouton ajoute à l'envoi.
  const send = (extra: Values = {}) => {
    const found = Object.fromEntries(Object.entries(check?.(data) ?? {}).filter(([, message]) => message)) as Record<string, string>
    form.clearErrors()
    if (Object.keys(found).length > 0) return form.setError(found)
    form.transform((values) => ({ ...(payload(values as T) as Values), ...extra }))
    // Une fois enregistré, ce qui est à l'écran devient le point de départ : la
    // garde contre la perte d'une saisie se tait.
    form.submit(method, url, { preserveScroll: true, onSuccess: () => form.setDefaults() })
  }
  const onSubmit = (event: FormEvent) => {
    event.preventDefault()
    send()
  }

  return { data, errors, set, bind, send, onSubmit, dirty: form.isDirty && !form.processing, processing: form.processing }
}
