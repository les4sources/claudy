import type { ReactNode } from 'react'

import { formatCents } from '../../utils/money'
import { Badge, Button, Card, Money } from '../ui'

export type Waiting = {
  id: number
  name: string
  status: string | null
  number: string | null
  entity: string | null
  due: string | null
  daysLate: number
  amountCents: number
  received: string | null
  url: string
  // Encore dans la boite de réception : on l'encode ; sinon on la traite.
  encodeUrl: string | null
}

// Des factures qui ne sont pas dans la file (pas encore ventilées, ou pas
// encore encodées) mais dont l'échéance court déjà.
export function WaitingInvoices({ title, cents, rows, sub }: { title: string; cents: number; rows: Waiting[]; sub: ReactNode }) {
  return (
    <Card title={`${title} · ${formatCents(cents)}`} badge={rows.length} sub={sub}>
      <div className="ui-bk-entries is-flat">
        {rows.map((row) => (
          <div className="ui-bk-entry" key={row.id}>
            <div className="ui-bk-entry-m">
              <div className="ui-bk-tags">
                <a className="ui-bk-entry-t" href={row.url}>
                  {row.name}
                </a>
                {row.status && <Badge tone="yellow">{row.status}</Badge>}
                {row.entity && <Badge>{row.entity}</Badge>}
              </div>
              <span className={`ui-bk-entry-p${row.daysLate > 0 ? ' is-late' : ''}`}>
                {row.number ? `n° ${row.number}` : 'sans numéro'} · {row.due ? `échéance le ${row.due}` : 'sans échéance'}
                {row.daysLate > 0 && `, en retard de ${row.daysLate} j`}
                {row.received && ` · reçue le ${row.received}`}
              </span>
            </div>
            <div className="ui-bk-entry-a">
              <Money cents={row.amountCents} strong />
            </div>
            <Button small href={row.encodeUrl ?? row.url}>
              {row.encodeUrl ? 'Encoder' : 'Traiter'}
            </Button>
          </div>
        ))}
      </div>
    </Card>
  )
}
