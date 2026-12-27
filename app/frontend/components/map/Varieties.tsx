import { useState, type FormEvent } from 'react'

import { sendVisit } from '../../utils/visits'
import { ActionButton, Button, Empty, IconButton, Row, Rows, TextField } from '../ui'

export type Variety = { id: number; name: string; plants: number; url: string }

// Les variétés d'une espèce : en ajouter une, la renommer sur place, la
// supprimer tant qu'aucune plante vivante ne la porte.
export function Varieties({ varieties, canEdit, createUrl }: { varieties: Variety[]; canEdit: boolean; createUrl: string }) {
  const [renamed, setRenamed] = useState<number | null>(null)
  return (
    <>
      {varieties.length === 0 && <Empty>Aucune variété.</Empty>}
      <Rows>
        {varieties.map((variety) =>
          renamed === variety.id ? (
            <NameForm
              key={variety.id}
              label="Nom de la variété"
              initial={variety.name}
              submit="Renommer"
              send={(name) => sendVisit('patch', variety.url, { plant_variety: { name } }).then(() => setRenamed(null))}
              onCancel={() => setRenamed(null)}
            />
          ) : (
            <Row
              key={variety.id}
              title={variety.name}
              sub={[variety.plants > 0 ? `${variety.plants} plante${variety.plants > 1 ? 's' : ''}` : 'Aucune plante']}
              aside={
                canEdit && (
                  <span className="ui-mp-tools">
                    <IconButton icon="pencil" small label={`Renommer ${variety.name}`} onClick={() => setRenamed(variety.id)} />
                    {variety.plants === 0 && (
                      <ActionButton
                        icon="trash"
                        iconOnly
                        small
                        href={variety.url}
                        method="delete"
                        confirm={{ title: `Supprimer la variété « ${variety.name} » ?`, confirmLabel: 'Supprimer', danger: true }}
                      >
                        {`Supprimer ${variety.name}`}
                      </ActionButton>
                    )}
                  </span>
                )
              }
            />
          ),
        )}
      </Rows>
      {canEdit && (
        <NameForm key="new" label="Nouvelle variété" placeholder="Reinette Hernaut…" submit="Ajouter" send={(name) => sendVisit('post', createUrl, { plant_variety: { name } })} />
      )}
    </>
  )
}

function NameForm({
  label,
  initial = '',
  placeholder,
  submit,
  send,
  onCancel,
}: {
  label: string
  initial?: string
  placeholder?: string
  submit: string
  send: (name: string) => Promise<void>
  onCancel?: () => void
}) {
  const [name, setName] = useState(initial)
  const [busy, setBusy] = useState(false)

  const onSubmit = async (event: FormEvent) => {
    event.preventDefault()
    if (!name.trim() || busy) return
    setBusy(true)
    try {
      await send(name)
      setName('')
    } catch {
      // Refusé (déjà prise) ou connexion coupée : `Flash` le dit, le nom reste.
    } finally {
      setBusy(false)
    }
  }

  return (
    <form className="ui-mp-name" onSubmit={onSubmit}>
      <TextField label={label} hideLabel placeholder={placeholder ?? label} value={name} autoFocus={Boolean(onCancel)} onChange={(event) => setName(event.target.value)} />
      <Button type="submit" loading={busy}>
        {submit}
      </Button>
      {onCancel && (
        <Button variant="ghost" onClick={onCancel}>
          Annuler
        </Button>
      )}
    </form>
  )
}
