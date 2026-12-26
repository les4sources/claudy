// Ce qu'on VISE sur ce cycle, à côté de ce qu'on fait. Une target se pose au fil
// de l'eau, se coche quand elle est atteinte.
import { router, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { keep, sendVisit } from '../../utils/visits'
import { ActionButton, Button, Card, Check, Empty, TextField } from '../ui'
import { Mark, achievedText } from './parts'
import type { Target } from './types'

export function Targets({ targets, readonly, humanId, cycleId, url }: { targets: Target[]; readonly: boolean; humanId: number; cycleId: number; url: string }) {
  const form = useForm({ label: '' })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (!form.data.label.trim()) return
    router.post(url, { human_id: humanId, cycle_id: cycleId, label: form.data.label.trim() }, { ...keep, onSuccess: (page) => page.flash?.alert || form.reset() })
  }
  return (
    <Card title="Mes targets" sub="Ce que je vise ce cycle-ci." badge={targets.length > 0 ? achievedText(targets) : undefined}>
      {targets.length === 0 ? (
        <Empty>Aucune target pour ce cycle.</Empty>
      ) : (
        <ul className="ui-todos cy-targets">
          {targets.map(({ id, label, achieved, url: targetUrl }) => (
            <li key={id} className={`ui-todo${achieved ? ' is-done' : ''}`}>
              {readonly ? (
                <Mark checked={achieved} label={achieved ? 'Atteinte' : 'Pas atteinte'} />
              ) : (
                <Check checked={achieved} label={achieved ? `« ${label} » n’est pas atteinte` : `« ${label} » est atteinte`} onToggle={() => sendVisit('patch', `${targetUrl}/toggle_achieved`)} />
              )}
              <div className="ui-todo-m">
                <span className="ui-todo-t">{label}</span>
              </div>
              {!readonly && (
                <ActionButton iconOnly small icon="trash" method="delete" href={targetUrl} confirm={{ title: 'Supprimer cette target ?', text: `« ${label} »`, confirmLabel: 'Supprimer', danger: true }}>
                  {`Supprimer « ${label} »`}
                </ActionButton>
              )}
            </li>
          ))}
        </ul>
      )}
      {!readonly && (
        <form className="cy-inline" onSubmit={submit}>
          <TextField label="Nouvelle target" hideLabel placeholder="Une phrase, un cap…" autoComplete="off" value={form.data.label} onChange={(event) => form.setData('label', event.target.value)} />
          <Button type="submit" small>
            Ajouter
          </Button>
        </form>
      )}
    </Card>
  )
}
