// Paramètres › Tarifs : le barème, par domaine. Rendu par `RatesController#index`
// (`Settings::RateProps`).
import { Head } from '@inertiajs/react'
import { useMemo, useState } from 'react'

import { RateDialog, type Rate } from '../../components/settings/RateDialog'
import { Badge, Button, Empty, Money, PageHeader, Table, TextField, type Column } from '../../components/ui'
import { fold } from '../../utils/fold'

export type Props = { groups: { name: string; rates: Rate[] }[] }

export default function Index({ groups }: Props) {
  const [query, setQuery] = useState('')
  const [editing, setEditing] = useState<Rate | null>(null)
  const shown = useMemo(() => {
    const needle = fold(query.trim())
    return groups
      .map((group) => ({ ...group, rates: group.rates.filter((rate) => fold(`${group.name} ${rate.label} ${rate.key}`).includes(needle)) }))
      .filter((group) => group.rates.length > 0)
  }, [groups, query])

  return (
    <>
      <Head title="Tarifs" />
      <PageHeader title="Tarifs" phrase="Les prix que Claudy applique. Un changement ne touche jamais un devis ou un décompte déjà daté." />
      {groups.length === 0 ? (
        <Empty title="Aucun tarif paramétré">
          Les prix appliqués sont ceux codés dans le catalogue. Lance <code>rake rates:seed_from_catalog</code> pour les rendre modifiables ici.
        </Empty>
      ) : (
        <div className="ui-stack">
          <TextField type="search" label="Chercher un tarif" placeholder="Draps, grande salle, van…" value={query} onChange={(event) => setQuery(event.target.value)} />
          {shown.length === 0 && <Empty>Aucun tarif ne correspond.</Empty>}
          {shown.map((group) => (
            <section key={group.name} className="ui-card ui-list-card" aria-label={group.name}>
              <div className="ui-card-h">
                <h2 className="ui-h3">{group.name}</h2>
              </div>
              <Table caption={group.name} rows={group.rates} rowKey={(rate) => rate.id} columns={columns(setEditing)} />
            </section>
          ))}
        </div>
      )}
      {editing && <RateDialog key={editing.id} rate={editing} onClose={() => setEditing(null)} />}
    </>
  )
}

const columns = (edit: (rate: Rate) => void): Column<Rate>[] => [
  {
    key: 'label',
    label: 'Tarif',
    render: (rate) => (
      <span className="ui-set-who">
        {rate.label}
        <small>{rate.key}</small>
      </span>
    ),
  },
  { key: 'upcoming', label: 'Programmé', mobile: 'bare', render: ({ upcoming }) => upcoming && <Badge tone="yellow">{upcoming}</Badge> },
  { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (rate) => (rate.percent ? `${rate.amountCents} %` : <Money cents={rate.amountCents} strong />) },
  {
    key: 'actions',
    label: 'Gestes',
    align: 'right',
    actions: true,
    render: (rate) => (
      <Button small variant="ghost" aria-label={`Modifier ${rate.label}`} onClick={() => edit(rate)}>
        Modifier
      </Button>
    ),
  },
]
