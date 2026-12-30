import { useEffect, useId, useState, type FormEvent } from 'react'

import { Button, Dialog, TextField } from '../ui'
import { useSend } from './useSend'
import type { sendVisit } from '../../utils/visits'

type Visit = Parameters<typeof sendVisit>

// Nommer un groupe de tâches ou une discussion, à la création ou après coup.
export function NameDialog({ open, title, initial = '', submitLabel, onClose, visit }: { open: boolean; title: string; initial?: string; submitLabel: string; onClose: () => void; visit: (name: string) => Visit }) {
  const [name, setName] = useState(initial)
  const { busy, send } = useSend()
  const id = useId()
  useEffect(() => {
    if (open) setName(initial)
  }, [open, initial])

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (name.trim() && (await send(...visit(name.trim())))) onClose()
  }

  return (
    <Dialog
      open={open}
      onClose={onClose}
      title={title}
      footer={
        <>
          <Button small variant="primary" type="submit" form={id} loading={busy} disabled={!busy && !name.trim()}>
            {submitLabel}
          </Button>
          <Button small onClick={onClose}>
            Annuler
          </Button>
        </>
      }
    >
      <form id={id} onSubmit={submit}>
        <TextField label="Nom" autoComplete="off" data-autofocus value={name} onChange={(event) => setName(event.target.value)} />
      </form>
    </Dialog>
  )
}
