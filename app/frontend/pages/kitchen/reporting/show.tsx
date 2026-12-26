// Le bilan de la cuisine : ce qu'elle a facturé, encaissé et coûté sur une
// période (l'année en cours d'office : un mois isolé ne dit rien, les courses
// tombent d'un côté et les repas de l'autre). Données : `Kitchen::ReportingProps`.
import { Head, router } from '@inertiajs/react'
import { useEffect, useState, type FormEvent } from 'react'

import { Button, Card, DateField, Empty, Money, Notice, OPEN_STAY, PageHeader, Segmented, Stat, Stats, Status, StayModal, Table, type Segment, type StatusKind } from '../../../components/ui'

type Group = { name: string; count: number; priceCents: number }

export type Props = {
  from: string
  to: string
  periods: Segment[]
  billedCents: number
  // `null` : aucun compte désigné, le chiffre ne se lit pas.
  collectedCents: number | null
  expensesCents: number | null
  revenueAccount: string | null
  expenseAccounts: string[]
  expenseLines: { id: number; date: string; label: string | null; account: string; thirdParty: string | null; amountCents: number; reference: string; ledgerUrl: string }[]
  byFamily: Group[]
  byPerson: Group[]
  lines: {
    id: number
    date: string
    moment: string | null
    client: string
    stayUrl: string
    kind: string
    people: number
    priceCents: number
    responsible: string | null
    status: { kind: StatusKind; label: string }
  }[]
  people: number
  urls: { reporting: string; board: string; settings: string; servicesCsv: string; expensesCsv: string }
}

export default function Show(props: Props) {
  const { from, to, periods, billedCents, collectedCents, expensesCents, revenueAccount, expenseAccounts, expenseLines, byFamily, byPerson, lines, people, urls } = props
  const missing = <span className="ui-muted">Pas lisible</span>
  return (
    <StayModal>
      <Head title="Bilan de la cuisine" />
      <PageHeader
        crumbs={[{ label: 'Cuisine', href: urls.board }, { label: 'Bilan' }]}
        title="Bilan de la cuisine"
        phrase="Ce qu’elle a facturé, encaissé et coûté sur la période."
        actions={
          <>
            <Button icon="download" href={urls.servicesCsv}>
              Exporter les prestations
            </Button>
            <Button icon="download" href={urls.expensesCsv}>
              Exporter les dépenses
            </Button>
          </>
        }
      />
      <div className="ui-kt-bar">
        <Segmented label="Période" items={periods} />
        <Period from={from} to={to} url={urls.reporting} />
      </div>

      <div className="ui-stack">
        <Stats label="Chiffres de la période">
          <Stat label="Facturé" value={<Money cents={billedCents} />} sub={`${lines.length} prestation${lines.length > 1 ? 's' : ''}`} />
          <Stat
            label="Encaissé"
            value={collectedCents === null ? missing : <Money cents={collectedCents} />}
            sub={collectedCents === null ? 'Aucun compte de recette pour les repas' : <>Écart avec le facturé : <Money cents={billedCents - collectedCents} /></>}
          />
          <Stat
            label="Dépenses"
            value={expensesCents === null ? missing : <Money cents={expensesCents} />}
            sub={expensesCents === null ? 'Aucun compte de charge configuré' : expenseAccounts.join(', ')}
          />
          <Stat
            label="Résultat"
            value={expensesCents === null || collectedCents === null ? missing : <Money cents={collectedCents - expensesCents} />}
            sub={expensesCents === null ? 'Il manque les dépenses' : <>Sur le facturé : <Money cents={billedCents - expensesCents} /></>}
          />
        </Stats>
        {revenueAccount && (
          <p className="ui-hint">
            L’écart vient des acomptes et des soldes : une prestation facturée dans la période peut avoir été payée avant ou après. L’encaissé se lit au grand livre, compte {revenueAccount}.
          </p>
        )}
        {expensesCents === null && (
          <Notice tone="todo" title="Aucun compte de charge n’est configuré pour la cuisine." action={<Button small href={urls.settings}>Régler les comptes</Button>}>
            Tant qu’aucun compte n’est désigné, les dépenses ne se lisent pas, et un total de 0 € mentirait.
          </Notice>
        )}

        {lines.length > 0 && (
          <div className="ui-kt-pair">
            <Groups title="Par famille" label="Famille" rows={byFamily} />
            <Groups title="Par personne" label="S’en charge" rows={byPerson} />
          </div>
        )}

        <Card title="Prestations" badge={lines.length || undefined}>
          <Table
            caption="Prestations de la période"
            rows={lines}
            rowKey={(line) => line.id}
            empty={<Empty>Aucune prestation de cuisine sur cette période.</Empty>}
            columns={[
              {
                key: 'client',
                label: 'Séjour',
                render: (line) => (
                  <a href={line.stayUrl} {...OPEN_STAY}>
                    {line.client}
                  </a>
                ),
              },
              { key: 'date', label: 'Date', render: (line) => [line.date, line.moment?.toLowerCase()].filter(Boolean).join(', '), mobile: 'bare' },
              { key: 'kind', label: 'Prestation', render: (line) => line.kind, mobile: 'bare' },
              { key: 'people', label: 'Convives', align: 'right', render: (line) => line.people },
              { key: 'price', label: 'Prix', align: 'right', render: (line) => <Money cents={line.priceCents} />, mobile: 'aside' },
              { key: 'responsible', label: 'S’en charge', render: (line) => line.responsible ?? 'Personne' },
              { key: 'status', label: 'Côté client', render: (line) => <Status {...line.status} />, mobile: 'bare' },
            ]}
            totals={{ label: 'Total', values: { people, price: <Money cents={billedCents} /> } }}
          />
        </Card>

        {expensesCents !== null && (
          <Card title="Détail des dépenses" badge={expenseLines.length || undefined}>
            <Table
              caption="Dépenses de la période"
              rows={expenseLines}
              rowKey={(line) => line.id}
              empty={<Empty>Aucune dépense de cuisine sur cette période.</Empty>}
              columns={[
                { key: 'label', label: 'Libellé', render: (line) => line.label ?? '—' },
                { key: 'date', label: 'Date', render: (line) => line.date, mobile: 'bare' },
                { key: 'account', label: 'Compte', render: (line) => line.account },
                { key: 'thirdParty', label: 'Tiers', render: (line) => line.thirdParty ?? '—' },
                { key: 'amount', label: 'Montant', align: 'right', render: (line) => <Money cents={line.amountCents} />, mobile: 'aside' },
                { key: 'reference', label: 'Écriture', render: (line) => <a href={line.ledgerUrl}>{line.reference}</a> },
              ]}
              totals={{ label: 'Total des dépenses', values: { amount: <Money cents={expensesCents} /> } }}
            />
          </Card>
        )}
      </div>
    </StayModal>
  )
}

function Period({ from, to, url }: { from: string; to: string; url: string }) {
  const [period, setPeriod] = useState({ from, to })
  // Une pastille choisie : les dates la suivent.
  useEffect(() => setPeriod({ from, to }), [from, to])
  const submit = (event: FormEvent) => {
    event.preventDefault()
    router.get(url, period, { preserveState: true, preserveScroll: true })
  }
  return (
    <form className="ui-kt-period" onSubmit={submit}>
      <DateField label="Du" hideLabel value={period.from} onChange={(event) => setPeriod({ ...period, from: event.target.value })} />
      <span aria-hidden="true">au</span>
      <DateField label="Au" hideLabel value={period.to} onChange={(event) => setPeriod({ ...period, to: event.target.value })} />
      <Button type="submit" small>
        Afficher
      </Button>
    </form>
  )
}

function Groups({ title, label, rows }: { title: string; label: string; rows: Group[] }) {
  return (
    <Card title={title}>
      <Table
        caption={title}
        rows={rows}
        rowKey={(row) => row.name}
        columns={[
          { key: 'name', label, render: (row) => row.name },
          { key: 'count', label: 'Lignes', align: 'right', render: (row) => row.count },
          { key: 'price', label: 'Prix', align: 'right', render: (row) => <Money cents={row.priceCents} />, mobile: 'aside' },
        ]}
      />
    </Card>
  )
}
