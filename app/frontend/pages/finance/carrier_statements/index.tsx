// PORTEURS D'ACTIVITÉ : ce que la maison doit aux personnes qui animent, et
// leurs relevés. Rendu par `Finance::CarrierStatementsController#index`.
import { Head, Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, DateField, Empty, Money, Notice, PageHeader, Status, Table, type Column, type StatusKind } from '../../../components/ui'

type Pending = { id: string; date: string | null; activity: string | null; feeCents: number; url: string }
type Statement = { id: number; period: string; totalCents: number; status: { kind: StatusKind; label: string }; url: string }

type Carrier = {
  id: number
  name: string
  payee: string | null
  noEmail: boolean
  pendingCents: number
  pending: Pending[]
  statements: Statement[]
}

type Period = { from: string; to: string }

export type Props = {
  guide: GuideProps
  carriers: Carrier[]
  period: Period
  urls: { create: string; outcomes: string; year: string | null }
}

export default function Index({ guide, carriers, period, urls }: Props) {
  return (
    <>
      <Head title="Porteurs d’activité" />
      <PageHeader
        dense
        title="Porteurs d’activité"
        phrase="Ce que la maison doit aux personnes qui animent, et à qui cuisine les repas. Une prestation ne se relève qu’une fois."
        actions={urls.year && <Button href={urls.year}>L’année des porteurs</Button>}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {carriers.length === 0 && (
          <Empty title="Aucune prestation à relever, et aucun relevé">
            Une prestation apparaît ici une fois que son porteur a dit, dans <a href={urls.outcomes}>« À confirmer »</a>, qu’elle a bien eu lieu ; un repas, le lendemain du service.
          </Empty>
        )}
        {carriers.map((carrier) => (
          <Card key={carrier.id} title={carrier.name} sub={carrier.payee && `Payé via ${carrier.payee}`}>
            <div className="ui-stack">
              {carrier.noEmail && <Notice tone="todo">Pas d’adresse email : le relevé se partagera par son lien.</Notice>}
              {carrier.pending.length === 0 ? (
                <p className="ui-body">Rien de neuf à relever.</p>
              ) : (
                <>
                  <Table
                    caption={`Les prestations de ${carrier.name} à relever`}
                    rows={carrier.pending}
                    rowKey={(booking) => booking.id}
                    columns={PENDING}
                    totals={{ label: 'À relever', values: { fee: <Money cents={carrier.pendingCents} strong /> } }}
                  />
                  <Generate carrier={carrier} period={period} url={urls.create} />
                </>
              )}
              {carrier.statements.length > 0 && (
                <Table caption={`Les relevés de ${carrier.name}`} rows={carrier.statements} rowKey={(statement) => statement.id} columns={STATEMENTS} />
              )}
            </div>
          </Card>
        ))}
      </div>
    </>
  )
}

// La période se choisit porteur par porteur : chacun a son rythme.
function Generate({ carrier, period, url }: { carrier: Carrier; period: Period; url: string }) {
  const form = useForm(period)
  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform(({ from, to }) => ({ human_id: carrier.id, period_from: from, period_to: to }))
    form.post(url, { preserveScroll: true })
  }
  return (
    <form className="ui-bk-inline ui-bk-start" onSubmit={submit} aria-label={`Générer le relevé de ${carrier.name}`}>
      <DateField label="Du" value={form.data.from} onChange={(event) => form.setData('from', event.target.value)} />
      <DateField label="Au" value={form.data.to} onChange={(event) => form.setData('to', event.target.value)} />
      <Button type="submit" loading={form.processing}>
        Générer le relevé
      </Button>
      <p className="ui-hint">Un brouillon, à relire avant de l’émettre.</p>
    </form>
  )
}

const PENDING: Column<Pending>[] = [
  { key: 'activity', label: 'Prestation', render: (booking) => <a className="ui-row-t" href={booking.url}>{booking.activity ?? 'Activité supprimée'}</a> },
  { key: 'date', label: 'Date', render: (booking) => booking.date ?? '—' },
  { key: 'fee', label: 'Rémunération', align: 'right', mobile: 'aside', render: (booking) => <Money cents={booking.feeCents} /> },
]

const STATEMENTS: Column<Statement>[] = [
  {
    key: 'period',
    label: 'Relevé',
    render: (statement) => (
      <Link className="ui-row-t" href={statement.url}>
        {statement.period}
      </Link>
    ),
  },
  { key: 'status', label: 'Statut', mobile: 'bare', render: (statement) => <Status {...statement.status} /> },
  { key: 'total', label: 'Total', align: 'right', mobile: 'aside', render: (statement) => <Money cents={statement.totalCents} /> },
]
