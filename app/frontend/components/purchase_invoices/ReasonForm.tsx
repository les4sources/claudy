import { useState, type FormEvent } from 'react'

import { sendVisit } from '../../utils/visits'
import { Button, TextField } from '../ui'

// Un geste qui demande un pourquoi : contester, défaire. Le motif reste sur la
// facture, et part avec le geste.
export function ReasonForm({ href, label, placeholder = 'Pourquoi ?', button, data = {} }: { href: string; label: string; placeholder?: string; button: string; data?: Record<string, string> }) {
  const [reason, setReason] = useState('')
  const [sending, setSending] = useState(false)
  const submit = (event: FormEvent) => {
    event.preventDefault()
    setSending(true)
    sendVisit('post', href, { ...data, reason })
      .catch(() => {})
      .finally(() => setSending(false))
  }
  return (
    <form className="ui-form" onSubmit={submit}>
      <TextField label={label} required value={reason} placeholder={placeholder} onChange={(event) => setReason(event.target.value)} />
      <div className="ui-form-act">
        <Button type="submit" loading={sending} disabled={reason.trim() === ''}>
          {button}
        </Button>
      </div>
    </form>
  )
}
