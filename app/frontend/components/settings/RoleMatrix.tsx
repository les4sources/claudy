// Un tableau à cocher : une ligne par compte (ou par section du Guide), une
// colonne par rôle. Seules les lignes modifiées partent : deux personnes qui
// règlent les accès en même temps ne s'écrasent pas.
import { router } from '@inertiajs/react'
import { useState, type ReactNode } from 'react'

import { Button, FormActions, Table, UnsavedGuard, type SelectOption } from '../ui'

export type MatrixRow = { id: number; name: string; roles: string[] }

export function RoleMatrix<T extends MatrixRow>({
  label,
  corner,
  rows,
  roles,
  describe,
  cellLabel,
  param,
  url,
  submitLabel,
}: {
  label: string
  corner: string
  rows: T[]
  roles: SelectOption[]
  describe: (row: T) => ReactNode
  cellLabel: (row: T, role: SelectOption) => string
  // La clé attendue par Rails (`users`, `chapters`).
  param: string
  url: string
  submitLabel: string
}) {
  const [changes, setChanges] = useState<Record<number, string[]>>({})
  const [busy, setBusy] = useState(false)
  const count = Object.keys(changes).length

  const toggle = (row: T, role: string) => {
    const current = changes[row.id] ?? row.roles
    const next = current.includes(role) ? current.filter((other) => other !== role) : [...current, role]
    const back = next.length === row.roles.length && next.every((other) => row.roles.includes(other))
    setChanges(({ [row.id]: _, ...others }) => (back ? others : { ...others, [row.id]: next }))
  }

  const save = () =>
    router.patch(
      url,
      // Un compte sans plus aucun rôle part avec une valeur vide : une liste vide
      // disparaîtrait de l'envoi.
      { [param]: Object.fromEntries(Object.entries(changes).map(([id, picked]) => [id, picked.length > 0 ? picked : ['']])) },
      { preserveScroll: true, preserveState: true, onStart: () => setBusy(true), onSuccess: () => setChanges({}), onFinish: () => setBusy(false) },
    )

  return (
    <>
      <UnsavedGuard dirty={count > 0 && !busy} />
      <div className="ui-set-matrix">
        <Table
          caption={label}
          rows={rows}
          rowKey={(row) => row.id}
          rowClass={(row) => (changes[row.id] ? 'is-changed' : undefined)}
          columns={[
            { key: 'name', label: corner, render: describe },
            ...roles.map((role) => ({
              key: String(role.value),
              label: role.label,
              render: (row: T) => (
                <label>
                  <input
                    type="checkbox"
                    aria-label={cellLabel(row, role)}
                    checked={(changes[row.id] ?? row.roles).includes(String(role.value))}
                    onChange={() => toggle(row, String(role.value))}
                  />
                </label>
              ),
            })),
          ]}
        />
      </div>
      <FormActions>
        <Button variant="primary" loading={busy} disabled={count === 0} onClick={save}>
          {submitLabel}
        </Button>
        {count > 0 && <span className="ui-hint">{count === 1 ? '1 ligne modifiée' : `${count} lignes modifiées`}</span>}
      </FormActions>
    </>
  )
}
