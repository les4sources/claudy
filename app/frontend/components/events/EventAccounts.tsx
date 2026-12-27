// L'onglet Comptabilité d'un événement (`Settings::EventAccountsProps`) : ce qui
// est encaissé, les frais fixes, puis ce qui revient à chacun.
import { useForm } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { centsToInput, formatCents } from '../../utils/money'
import { priceError, priceParam } from '../settings/fields'
import { ActionButton, Avatar, Badge, Button, Card, Empty, Facts, Money, MoneyField, Notice, Status, Table, TextField, type AvatarPerson, type StatusKind } from '../ui'

type State = { kind: StatusKind; label: string }
type Cost = { id: number; label: string; amountCents: number; space: boolean; url: string }

export type EventAccountsProps = {
  revenue: { estimateCents: number | null; totalCents: number; lines: { id: number; date: string; label: string; cashAccount: string; account: string; amountCents: number }[] }
  stays: { id: number; name: string; url: string; paidCents: number }[]
  sharing: { percent: number; own: boolean; team: string | null; possible: boolean }
  costs: { totalCents: number; lines: Cost[]; bookings: { id: number; name: string; amountCents: number; url: string }[] }
  settlement: {
    // Rien tant que l'événement n'est pas réglé : tout se recalcule.
    status: State | null
    revenueCents: number
    costsCents: number
    baseCents: number
    percent: number
    organizersCents: number
    houseCents: number
    totalCents: number
    lines: { id: number; person: AvatarPerson; weight: number; amountCents: number; transfer: State | null }[]
  }
  urls: { edit: string; costs: string; settle: string | null; unallocated: string | null; payables: string | null }
}

export function EventAccounts({ accounts }: { accounts: EventAccountsProps }) {
  return (
    <div className="ui-set-split">
      <div className="ui-stack">
        <Revenue accounts={accounts} />
        <Costs costs={accounts.costs} url={accounts.urls.costs} settled={accounts.settlement.status !== null} />
      </div>
      <div className="ui-stack">
        <Settlement accounts={accounts} />
      </div>
    </div>
  )
}

function Revenue({ accounts: { revenue, stays, urls } }: { accounts: EventAccountsProps }) {
  const { estimateCents, totalCents, lines } = revenue
  const paidCents = stays.reduce((total, stay) => total + stay.paidCents, 0)
  return (
    <Card
      title="Recettes"
      sub={estimateCents !== null && (lines.length > 0 ? <s>Estimation {formatCents(estimateCents)}</s> : `Estimation ${formatCents(estimateCents)}`)}
    >
      {lines.length === 0 ? (
        <p className="ui-body">
          Aucune recette rattachée pour l’instant. Elle se rattache dans {urls.unallocated ? <a href={urls.unallocated}>Comptabilité › À affecter</a> : 'Comptabilité › À affecter'}, en choisissant
          cet événement pour la ligne de banque.
        </p>
      ) : (
        <Table
          caption="Recettes rattachées"
          rows={lines}
          rowKey={(line) => line.id}
          columns={[
            {
              key: 'label',
              label: 'Libellé',
              render: ({ label, cashAccount }) => (
                <span className="ui-set-who">
                  {label}
                  <small>{cashAccount}</small>
                </span>
              ),
            },
            { key: 'date', label: 'Date', render: ({ date }) => <span className="ui-nowrap">{date}</span> },
            { key: 'account', label: 'Compte', render: ({ account }) => account },
            { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: ({ amountCents }) => <Money cents={amountCents} /> },
          ]}
          totals={{ label: 'Total encaissé', values: { amount: <Money cents={totalCents} strong /> } }}
        />
      )}
      {stays.length > 0 && (
        <div className="ui-set-after">
          <Notice tone="todo" title={stays.length > 1 ? `${stays.length} séjours liés par une réservation d’espace` : '1 séjour lié par une réservation d’espace'}>
            <p>
              {paidCents > 0 && `${formatCents(paidCents)} encaissés. `}Rien n’est rattaché d’office : ils ont pu louer la salle pour autre chose.
            </p>
            <ul>
              {stays.map((stay) => (
                <li key={stay.id}>
                  <a href={stay.url}>{stay.name}</a>
                  {stay.paidCents > 0 && `, ${formatCents(stay.paidCents)} encaissés`}
                </li>
              ))}
            </ul>
          </Notice>
        </div>
      )}
    </Card>
  )
}

function Costs({ costs: { lines, bookings, totalCents }, url, settled }: { costs: EventAccountsProps['costs']; url: string; settled: boolean }) {
  const [editing, setEditing] = useState<number | null>(null)
  return (
    <Card title="Frais fixes" sub="Ils se déduisent de la recette avant le partage.">
      <Table
        caption="Frais fixes"
        rows={lines}
        rowKey={(line) => line.id}
        empty={<Empty>Aucun frais fixe pour l’instant.</Empty>}
        detail={(line) => editing === line.id && <CostForm cost={line} url={line.url} onDone={() => setEditing(null)} />}
        columns={[
          {
            key: 'label',
            label: 'Libellé',
            render: ({ label, space }) => (
              <span className="ui-badges">
                {label} {space && <Badge tone="stay">Espace</Badge>}
              </span>
            ),
          },
          { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: ({ amountCents }) => <Money cents={amountCents} /> },
          {
            key: 'actions',
            label: 'Modifier ou retirer',
            actions: true,
            align: 'right',
            render: ({ id, label, url: costUrl }) =>
              !settled && (
                <span className="ui-badges">
                  <Button small variant="ghost" aria-expanded={editing === id} aria-label={`Modifier ${label}`} onClick={() => setEditing(editing === id ? null : id)}>
                    Modifier
                  </Button>
                  <ActionButton small variant="ghost" icon="trash" iconOnly href={costUrl} method="delete" confirm={{ title: `Retirer « ${label} » des frais ?`, confirmLabel: 'Retirer', danger: true }}>
                    {`Retirer ${label}`}
                  </ActionButton>
                </span>
              ),
          },
        ]}
        totals={{ label: 'Total', values: { amount: <Money cents={totalCents} strong /> } }}
      />
      {!settled && (
        <>
          {bookings.length > 0 && (
            <div className="ui-ev-bookings">
              <h3 className="ui-over">Réservations d’espace rattachées</h3>
              {bookings.map((booking) => (
                <p key={booking.id}>
                  <span>
                    {booking.name}, <Money cents={booking.amountCents} />
                  </span>
                  <ActionButton small href={booking.url}>
                    Ajouter en frais
                  </ActionButton>
                </p>
              ))}
            </div>
          )}
          <CostForm key={lines.length} url={url} />
        </>
      )}
    </Card>
  )
}

function CostForm({ cost, url, onDone }: { cost?: Cost; url: string; onDone?: () => void }) {
  const form = useForm({ label: cost?.label ?? '', amount: cost ? centsToInput(cost.amountCents) : '' })
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.clearErrors()
    const amount = priceError(form.data.amount, { required: true })
    if (!form.data.label.trim() || amount) return form.setError({ ...(!form.data.label.trim() && { label: 'Dis à quoi il correspond.' }), ...(amount && { amount }) } as never)
    form.transform((data) => ({ event_cost: { label: data.label, amount: priceParam(data.amount) } }))
    form.submit(cost ? 'patch' : 'post', url, { preserveScroll: true, onSuccess: onDone })
  }
  return (
    <form className="ui-ev-cost" onSubmit={submit} noValidate>
      <TextField label={cost ? 'Libellé' : 'Nouveau frais'} placeholder="Matériel, intervenant extérieur…" autoComplete="off" value={form.data.label} error={form.errors.label} onChange={({ target }) => form.setData('label', target.value)} />
      <MoneyField label="Montant" value={form.data.amount} error={form.errors.amount} onChange={({ target }) => form.setData('amount', target.value)} />
      <Button type="submit" loading={form.processing}>
        {cost ? 'Enregistrer' : 'Ajouter'}
      </Button>
    </form>
  )
}

function Settlement({ accounts: { settlement, sharing, urls } }: { accounts: EventAccountsProps }) {
  const { status, baseCents, percent, lines, organizersCents, houseCents } = settlement
  const weights = lines.reduce((total, line) => total + line.weight, 0)
  return (
    <Card title="Répartition" sub={status ? undefined : 'Recalculée à chaque affichage, tant que rien n’est réglé.'}>
      {status && <Status {...status} />}
      <Facts
        items={[
          { label: 'Encaissé', value: <Money cents={settlement.revenueCents} /> },
          { label: 'Frais fixes', value: <Money cents={0 - settlement.costsCents} /> },
          { label: 'À partager', value: <Money cents={baseCents} strong /> },
          { label: 'Taux organisateurs', value: `${percent} %, ${sharing.own ? 'propre à cet événement' : 'le taux général'}` },
          { label: 'Aux organisateurs', value: <Money cents={organizersCents} strong /> },
          { label: 'Aux 4 Sources', value: <Money cents={houseCents} strong /> },
          { label: 'Pôle', value: sharing.team ?? 'Aucun' },
        ]}
      />
      {baseCents <= 0 && (
        <div className="ui-set-after">
          <Notice>Rien à partager : rien ne revient aux organisateurs, et un déficit reste à la maison.</Notice>
        </div>
      )}
      {lines.length > 0 && (
        <ul className="ui-ev-shares">
          {lines.map((line) => (
            <li key={line.id}>
              <Avatar person={line.person} small />
              <span>
                {line.person.name}
                <small>
                  poids {line.weight}
                  {weights > 0 && `, ${Math.round((100 * line.weight) / weights)} %`}
                </small>
                {line.transfer && <Status {...line.transfer} />}
              </span>
              <Money cents={line.amountCents} strong />
            </li>
          ))}
        </ul>
      )}
      <div className="ui-set-after">
        {status ? (
          <p className="ui-body">
            Les parts sont figées et attendent dans {urls.payables ? <a href={urls.payables}>Comptabilité › À payer</a> : 'Comptabilité › À payer'}. Elles se soldent par rapprochement bancaire ; une
            correction passe par une contre-passation.
          </p>
        ) : !sharing.possible ? (
          <p className="ui-body">
            Pas encore d’organisateur : rien ne peut être réparti. <a href={urls.edit}>En ajouter</a>
          </p>
        ) : (
          urls.settle && (
            <ActionButton
              variant="primary"
              href={urls.settle}
              confirm={{
                title: 'Régler cet événement ?',
                text: 'Le partage est figé, l’écriture passée, et les parts apparaissent dans « À payer ». Une correction demandera une contre-passation.',
                confirmLabel: 'Régler l’événement',
              }}
            >
              Régler l’événement
            </ActionButton>
          )
        )}
      </div>
    </Card>
  )
}
