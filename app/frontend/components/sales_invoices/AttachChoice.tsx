// Une facture, plusieurs réservations (Michael, 2026-12-30) : le même geste des
// deux côtés, choisir la facture depuis la réservation, ou l'inverse.
import type { RequestPayload } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { keep } from '../../utils/visits'
import { Button, SearchableSelect, type SelectOption } from '../ui'

export type AttachChoiceProps = {
  label: string
  placeholder: string
  options: SelectOption[]
  url: string
  data: (value: string) => RequestPayload
}

export function AttachChoice({ label, placeholder, options, url, data }: AttachChoiceProps) {
  const [value, setValue] = useState('')
  const [busy, setBusy] = useState(false)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!value || busy) return
    setBusy(true)
    router.post(url, data(value), { ...keep, onSuccess: () => setValue(''), onFinish: () => setBusy(false) })
  }

  return (
    <form className="ui-bk-pick is-duo" onSubmit={submit}>
      <SearchableSelect label={label} clearable options={options} value={value} placeholder={placeholder} onChange={setValue} />
      <Button type="submit" disabled={!value} loading={busy}>
        Rattacher
      </Button>
    </form>
  )
}
