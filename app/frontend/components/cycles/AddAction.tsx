// Ajouter une action au cycle affiché. Le formulaire reste ouvert, avec sa
// catégorie et son pôle : au début d'un cycle, on en encode une dizaine.
import { useForm } from '@inertiajs/react'
import { useRef, type FormEvent } from 'react'

import { keep } from '../../utils/visits'
import { Button, Card } from '../ui'
import { ActionFields, actionParams, checkAction, type ActionData, type Choices } from './ActionFields'

export function AddAction({ url, humanId, cycleId, choices }: { url: string; humanId: number; cycleId: number; choices: Choices }) {
  const form = useForm<ActionData>({ label: '', category: 'ponctuelle', teamId: '', unitHours: '', occurrences: '1' })
  const element = useRef<HTMLFormElement>(null)

  const submit = (event: FormEvent) => {
    event.preventDefault()
    const errors = checkAction(form.data)
    form.clearErrors()
    if (Object.keys(errors).length > 0) return form.setError(errors as never)
    form.transform((data) => ({ cycle_action: { ...actionParams(data), human_id: humanId, cycle_id: cycleId } }))
    form.post(url, {
      ...keep,
      onSuccess: (page) => {
        if (page.flash?.alert) return
        form.reset('label', 'unitHours', 'occurrences')
        element.current?.querySelector('input')?.focus()
      },
    })
  }

  return (
    <Card title="Ajouter une action">
      <form ref={element} className="cy-add" onSubmit={submit} noValidate>
        <ActionFields
          data={form.data}
          errors={form.errors}
          choices={choices}
          set={(field, value) => {
            form.setData((data) => ({ ...data, [field]: value }))
            form.clearErrors(field)
          }}
        />
        <div>
          <Button type="submit" variant="primary" icon="plus" loading={form.processing}>
            Ajouter
          </Button>
        </div>
      </form>
    </Card>
  )
}
