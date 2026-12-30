import { useState } from 'react'

import { centsToInput } from '../../../utils/money'
import { Card, Money, Table, type Column, type SelectOption } from '../../ui'
import { AssignAccount } from './AccountPicker'
import type { PendingLine } from './types'

// Ce que personne n'a encore affecté cette année : ces lignes ne sont dans
// aucun compte, donc dans aucun chiffre.
export function PendingLines({ lines, targets }: { lines: PendingLine[]; targets: SelectOption[] }) {
  const [open, setOpen] = useState<number | null>(null)
  const columns: Column<PendingLine>[] = [
    { key: 'date', label: 'Date', render: (line) => <span className="ui-nowrap">{line.dateLabel}</span> },
    { key: 'source', label: 'Compte', render: (line) => line.account },
    {
      key: 'label',
      label: 'Libellé',
      mobile: 'title',
      render: (line) => (
        <>
          <a href={line.url}>{line.title}</a>
          {line.party && <span className="ui-bk-under">{line.party}</span>}
        </>
      ),
    },
    {
      key: 'account',
      label: 'Affecter',
      render: (line) => (
        <button type="button" className="ui-bk-acc" aria-expanded={open === line.id} aria-label={`Choisir le compte : ${line.title}, ${line.dateLabel}`} onClick={() => setOpen(open === line.id ? null : line.id)}>
          Choisir le compte
        </button>
      ),
    },
    { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.remainingCents} signed /> },
  ]
  return (
    <Card title="Pas encore affecté" waiting={lines.length} sub="Ces mouvements ne sont dans aucun compte : le résultat de l’année ne les compte pas.">
      <Table
        caption="Lignes à affecter"
        columns={columns}
        rows={lines}
        rowKey={(line) => line.id}
        detail={(line) => (open === line.id ? <AssignAccount line={line} amount={centsToInput(line.remainingCents)} targets={targets} onClose={() => setOpen(null)} /> : null)}
      />
    </Card>
  )
}
