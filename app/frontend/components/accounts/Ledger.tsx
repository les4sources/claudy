import { useState } from 'react'

import { ActionButton, Empty, Icon, Money, Table } from '../ui'
import type { LedgerEntry, LedgerGroup } from './types'

// LE GRAND LIVRE REPLIÉ (Michael, 2026-08-19) : une ligne « Bar, juillet 2026 »
// et son total plutôt que cinquante bières. Les règlements ne se replient
// jamais : un virement est un événement daté qu'on vient vérifier.
export function Ledger({ groups }: { groups: LedgerGroup[] }) {
  const [open, setOpen] = useState<string[]>([])
  const toggle = (key: string) => setOpen((keys) => (keys.includes(key) ? keys.filter((one) => one !== key) : [...keys, key]))
  const folded = (group: LedgerGroup) => group.entries.length > 1

  return (
    <Table
      caption="Le grand livre du compte"
      rows={groups}
      rowKey={(group) => group.key}
      empty={<Empty title="Aucune écriture">Les consommations, les charges et les règlements de ce compte arrivent ici.</Empty>}
      detail={(group) => (folded(group) && open.includes(group.key) ? <Entries entries={group.entries} /> : null)}
      columns={[
        {
          key: 'label',
          label: 'Libellé',
          render: (group) =>
            folded(group) ? (
              <button type="button" className="ui-ma-fold" aria-expanded={open.includes(group.key)} onClick={() => toggle(group.key)}>
                <Icon name="right" size={14} />
                {group.label}
              </button>
            ) : (
              <>
                <span className="ui-ma-one">{group.label}</span>
                {group.communication && <small className="ui-xp-sub">« {group.communication} »</small>}
              </>
            ),
        },
        { key: 'period', label: 'Période', mobile: 'bare', render: (group) => group.period },
        { key: 'channel', label: 'Canal', render: (group) => group.channel },
        { key: 'count', label: 'Lignes', align: 'right', mobile: 'hide', render: (group) => (folded(group) ? group.entries.length : '') },
        { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (group) => <Amount cents={group.amountCents} /> },
        {
          key: 'delete',
          label: 'Supprimer',
          align: 'right',
          actions: true,
          render: (group) => (folded(group) ? null : <Remove entry={group.entries[0]} />),
        },
      ]}
    />
  )
}

function Entries({ entries }: { entries: LedgerEntry[] }) {
  return (
    <ul className="ui-ma-lines">
      {entries.map((entry) => (
        <li key={entry.id}>
          <span>
            {entry.label}
            {entry.detail && <small>{entry.detail}</small>}
          </span>
          <span className="ui-muted">{entry.date}</span>
          <Amount cents={entry.amountCents} />
          <Remove entry={entry} />
        </li>
      ))}
    </ul>
  )
}

// Ce qui est en faveur du compte se lit en vert, avec son signe.
function Amount({ cents }: { cents: number }) {
  return <span className={cents < 0 ? 'ui-ma-credit' : undefined}>{<Money cents={cents} />}</span>
}

function Remove({ entry }: { entry: LedgerEntry }) {
  if (entry.locked) {
    return (
      <span className="ui-muted ui-small" title="Rattachée à un décompte émis : elle ne se modifie plus.">
        verrouillée
      </span>
    )
  }
  return (
    <ActionButton
      href={entry.url}
      method="delete"
      icon="trash"
      iconOnly
      small
      confirm={{ title: 'Supprimer cette écriture ?', text: `« ${entry.label} », le ${entry.date}.`, confirmLabel: 'Supprimer', danger: true }}
    >
      {`Supprimer « ${entry.label} »`}
    </ActionButton>
  )
}
