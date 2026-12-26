// FACTURATION (Michael, 2026-07-26) : qu'est-ce qui reste à facturer ? Les
// séjours passés d'abord, leur facture est en retard ; puis ceux à venir, qu'on
// peut préparer. Dessous, ce qui a été envoyé, une année à la fois.
// Rendu par `InvoicingController#index` (`Invoicing::PageProps`).
import { Head } from '@inertiajs/react'

import { ActionButton, Button, Card, Money, Notice, OPEN_STAY, PageHeader, Segmented, StayModal, Table, type Column, type Segment } from '../../components/ui'

type Line = {
  key: string
  label: string
  // Le nom du groupe, quand c'est quelqu'un d'autre qu'on facture.
  group: string | null
  stay: boolean
  url: string
  dates: string | null
  kind: string
  amountCents: number | null
}

export type Props = {
  past: (Line & { invoiceUrl: string })[]
  upcoming: (Line & { invoiceUrl: string })[]
  unpriced: (Line & { since: string | null })[]
  sent: (Line & { reopenUrl: string })[]
  sentYears: Segment[]
}

const plural = (count: number, word: string) => `${count} ${word}${count > 1 ? 's' : ''}`

export default function Index({ past, upcoming, unpriced, sent, sentYears }: Props) {
  const count = past.length + upcoming.length
  return (
    <StayModal>
      <Head title="Facturation" />
      <PageHeader
        title="Facturation"
        phrase={
          count === 0
            ? 'Aucune facture en attente : tout ce qui devait être facturé l’a été.'
            : `${plural(count, 'facture')} à fournir, dont ${past.length} pour des séjours déjà passés.`
        }
      />
      <div className="ui-stack">
        {unpriced.length > 0 && (
          <Notice tone="no" title={`${plural(unpriced.length, 'réservation')} sans tarif défini`}>
            <p>Impossible de facturer tant que le montant n’est pas tranché.</p>
            <ul>
              {unpriced.map((line) => (
                <li key={line.key}>
                  <Source line={line} />
                  {line.since && `, le ${line.since}`}
                </li>
              ))}
            </ul>
          </Notice>
        )}

        {past.length > 0 && (
          <Card title="Séjours passés" sub="Leur facture est en retard, les plus anciens d’abord." waiting={past.length}>
            <Lines caption="Factures à fournir, séjours passés" rows={past} action={toInvoice} />
          </Card>
        )}
        {upcoming.length > 0 && (
          <Card title="Séjours à venir" sub="En cours compris, les plus proches d’abord." badge={upcoming.length}>
            <Lines caption="Factures à fournir, séjours à venir" rows={upcoming} action={toInvoice} />
          </Card>
        )}

        {sentYears.length > 0 && (
          <Card title="Factures envoyées">
            <div className="ui-stack">
              <Segmented label="Année des factures envoyées" items={sentYears} />
              <Lines
                caption="Factures envoyées"
                rows={sent}
                action={(line) => (
                  <ActionButton href={line.reopenUrl} method="patch" variant="ghost" small icon="undo">
                    Remettre à fournir
                  </ActionButton>
                )}
              />
            </div>
          </Card>
        )}
      </div>
    </StayModal>
  )
}

const toInvoice = (line: Props['past'][number]) => (
  <Button small href={line.invoiceUrl}>
    Enregistrer la facture
  </Button>
)

function Lines<T extends Line>({ caption, rows, action }: { caption: string; rows: T[]; action: Column<T>['render'] }) {
  return (
    <Table
      caption={caption}
      rows={rows}
      rowKey={(line) => line.key}
      columns={[
        {
          key: 'label',
          label: 'Réservation',
          render: (line) => (
            <>
              <Source line={line} />
              {line.group && <small className="ui-xp-sub">{line.group}</small>}
            </>
          ),
        },
        { key: 'dates', label: 'Dates', mobile: 'bare', render: (line) => line.dates ?? '—' },
        { key: 'kind', label: 'Type', mobile: 'bare', render: (line) => line.kind },
        {
          key: 'amount',
          label: 'Montant',
          align: 'right',
          mobile: 'aside',
          render: (line) => (line.amountCents === null ? 'À définir' : <Money cents={line.amountCents} />),
        },
        { key: 'action', label: 'Action', align: 'right', actions: true, render: action },
      ]}
    />
  )
}

// Lire le séjour d'abord : il s'ouvre en panneau, pas en modification.
function Source({ line }: { line: Line }) {
  return (
    <a href={line.url} {...(line.stay && OPEN_STAY)}>
      {line.label}
    </a>
  )
}
