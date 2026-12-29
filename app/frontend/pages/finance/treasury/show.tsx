// SOLDE ET PRÉVISIONS : la trésorerie de la Fondation. La courbe et ses quatre
// chiffres, puis la liste derrière chacun : ce qui doit rentrer, ce qui doit
// sortir, ce qu'il faut assainir. Rendu par `Finance::TreasuryController#show`.
import { Head } from '@inertiajs/react'

import { Amount, type Detail, type DetailSource } from '../../../components/finance/Amount'
import { BalanceLine, type BalanceLineProps } from '../../../components/finance/BalanceLine'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Badge, Button, Card, Disclosure, Empty, Money, Notice, OPEN_STAY, PageHeader, Stat, Stats, Status, StayModal, Table, type Column } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Receivable = { id: number; name: string; url: string; dates: string; due: string; beyond: boolean; amountCents: number }
type Outflow = { key: number; label: string; url: string | null; badge: string | null; payee: string | null; due: string; amountCents: number }
type Account = { id: number; name: string; balanceCents: number; detail: DetailSource; asOf: string | null; verified: string | null }

type Treasury = {
  historyMonths: number
  horizonDays: number
  summary: {
    balanceCents: number
    asOf: string | null
    incomingCents: number
    lateCents: number
    outgoingCents: number
    lowestCents: number
    lowestOn: string
    details: { balance: Detail; incoming: Detail; late: Detail; outgoing: Detail; lowest: Detail }
  }
  chart: BalanceLineProps
  warnings: {
    staleDays: number | null
    unverified: { id: number; name: string; balanceCents: number; detail: DetailSource; countUrl: string | null }[]
    liabilities: { count: number; retainedCents: number; retained: Detail; beyond: Detail } | null
  }
  accounts: Account[]
  upcoming: Receivable[]
  late: Receivable[]
  stale: Receivable[]
  outflows: Outflow[]
  beyondCents: number
}

type Urls = { coda: string; payables: string; liabilities: string; recurringExpenses: string; unallocated: string }

export type Props = { guide: GuideProps; treasury: Treasury | null; urls?: Urls }

export default function Show({ guide, treasury, urls }: Props) {
  return (
    <StayModal>
      <Head title="Solde et prévisions" />
      <PageHeader dense title="Solde et prévisions" phrase="La trésorerie de la Fondation : ce qu’il y a, ce qui va rentrer, ce qui va sortir." />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {treasury && urls ? (
          <Sections treasury={treasury} urls={urls} />
        ) : (
          <Empty title="Aucune fondation">Aucune fondation parmi les entités juridiques actives : la trésorerie n’a pas de comptes à lire.</Empty>
        )}
      </div>
    </StayModal>
  )
}

function Sections({ treasury, urls }: { treasury: Treasury; urls: Urls }) {
  const { summary, stale, outflows, horizonDays } = treasury
  const { details } = summary
  const staleTotal = total(stale)
  return (
    <>
      <Warnings warnings={treasury.warnings} beyondCents={treasury.beyondCents} horizonDays={horizonDays} urls={urls} />
      <Stats label="Trésorerie de la Fondation">
        <Stat label="Solde disponible" value={<Amount cents={summary.balanceCents} detail={details.balance} />} sub={summary.asOf && `au ${summary.asOf}`} />
        <Stat
          label="À encaisser"
          value={<Amount cents={summary.incomingCents} detail={details.incoming} />}
          sub={
            summary.lateCents > 0 ? (
              <>
                soldes de séjours, dont <Amount cents={summary.lateCents} detail={details.late} /> de séjours passés
              </>
            ) : (
              'soldes de séjours'
            )
          }
        />
        <Stat label={`À payer (${horizonDays} jours)`} value={<Amount cents={summary.outgoingCents} detail={details.outgoing} />} sub="file « À payer », charges fixes, dettes et litiges" />
        <Stat label="Point bas projeté" value={<Amount cents={summary.lowestCents} detail={details.lowest} />} sub={`le ${summary.lowestOn}`} />
      </Stats>
      <Card
        title="La courbe"
        sub={`${treasury.historyMonths} mois de solde réel, puis ${horizonDays} jours projetés : les soldes de séjours confirmés à leur arrivée (aujourd’hui pour un séjour passé), les dettes à leur échéance.`}
      >
        <BalanceLine chart={treasury.chart} />
      </Card>
      <Card title="Comptes" badge={treasury.accounts.length}>
        <Table
          caption="Les comptes de trésorerie"
          rows={treasury.accounts}
          rowKey={(account) => account.id}
          empty={<Empty>Aucun compte de trésorerie.</Empty>}
          columns={[
            { key: 'name', label: 'Compte', render: (account) => account.name },
            { key: 'as_of', label: 'Solde au', render: (account) => account.asOf ?? '—' },
            {
              key: 'verified',
              label: 'Vérifié par',
              render: (account) => account.verified ?? <Status kind="todo" label="Non vérifié, hors total" />,
            },
            { key: 'balance', label: 'Solde', align: 'right', mobile: 'aside', render: (account) => <Amount cents={account.balanceCents} detail={account.detail} strong /> },
          ]}
        />
      </Card>
      <Card
        title="À encaisser : séjours à venir"
        badge={treasury.upcoming.length}
        sub={`Reste dû des séjours confirmés ou pré-confirmés, attendu à l’arrivée. Au-delà de ${horizonDays} jours, le séjour est listé mais n’entre pas dans la projection.`}
      >
        <Receivables rows={treasury.upcoming} caption="Séjours à venir" empty="Aucun solde de séjour à venir." horizon />
      </Card>
      <Card
        title="À encaisser : séjours passés pas encore soldés"
        badge={treasury.late.length}
        sub="Terminés depuis moins d’un an, comptés à encaisser aujourd’hui. Soit le client doit encore, soit le paiement est arrivé sans être relié au séjour : le relier le fait sortir de cette liste."
      >
        <Receivables rows={treasury.late} caption="Séjours passés" empty="Aucun séjour en retard." />
      </Card>
      <Card
        title="À payer"
        badge={outflows.length}
        sub={
          <>
            La file <a href={urls.payables}>« À payer »</a> de la Fondation, les <a href={urls.recurringExpenses}>charges fixes</a> sur {horizonDays} jours et les{' '}
            <a href={urls.liabilities}>dettes et litiges</a> sans facture pour leur montant retenu. Une dette échue ou sans échéance est projetée aujourd’hui ;
            une charge fixe s’efface quand la vraie facture du même tiers est encodée.
          </>
        }
      >
        <Table
          caption="Ce qui doit sortir"
          rows={outflows}
          rowKey={(outflow) => outflow.key}
          empty={<Empty>Rien à payer.</Empty>}
          totals={{ label: 'Total', values: { amount: <Money cents={total(outflows)} strong /> } }}
          columns={[
            {
              key: 'label',
              label: 'Dette',
              render: (outflow) => (
                <>
                  {outflow.url ? <a href={outflow.url}>{outflow.label}</a> : outflow.label} {outflow.badge && <Badge>{outflow.badge}</Badge>}
                </>
              ),
            },
            { key: 'payee', label: 'Bénéficiaire', render: (outflow) => outflow.payee ?? '—' },
            { key: 'due', label: 'Projetée le', render: (outflow) => outflow.due },
            { key: 'amount', label: 'Reste à payer', align: 'right', mobile: 'aside', render: (outflow) => <Money cents={outflow.amountCents} /> },
          ]}
        />
      </Card>
      <Disclosure summary={`À assainir : ${formatCents(staleTotal)} de reste dû sur des séjours terminés depuis plus d’un an`} count={stale.length}>
        <p className="ui-body">
          Presque toujours un paiement reçu mais jamais relié au séjour. Relier la ligne bancaire au séjour (écran <a href={urls.unallocated}>« À affecter »</a>)
          le fait sortir de cette liste ; une vraie dette oubliée se relance ou s’abandonne.
        </p>
        <Receivables rows={stale} caption="Séjours à assainir" empty="Rien à assainir." />
      </Disclosure>
    </>
  )
}

function Warnings({ warnings, beyondCents, horizonDays, urls }: { warnings: Treasury['warnings']; beyondCents: number; horizonDays: number; urls: Urls }) {
  const { staleDays, unverified, liabilities } = warnings
  return (
    <>
      {staleDays !== null && (
        <Notice tone="todo" action={<Button small href={urls.coda}>Importer un relevé</Button>}>
          Le dernier solde connu date d’il y a {staleDays} jours : importe les relevés CODA récents.
        </Notice>
      )}
      {unverified.map((account) => (
        <Notice key={account.id} tone="todo" title={account.name}>
          <Amount cents={account.balanceCents} detail={account.detail} /> selon les lignes, mais jamais vérifié par un comptage : hors du solde disponible.{' '}
          {account.countUrl && <a href={account.countUrl}>Compter la caisse</a>}
        </Notice>
      ))}
      {liabilities && (
        <Notice>
          <Amount cents={liabilities.retainedCents} detail={liabilities.retained} /> retenus pour {liabilities.count === 1 ? 'une dette ou un litige' : `${liabilities.count} dettes et litiges`} sans
          facture, déjà dans la courbe à leur date probable
          {beyondCents > 0 && (
            <>
              , sauf <Amount cents={beyondCents} detail={liabilities.beyond} /> au-delà des {horizonDays} jours
            </>
          )}. <a href={urls.liabilities}>Voir</a>
        </Notice>
      )}
    </>
  )
}

function Receivables({ rows, caption, empty, horizon = false }: { rows: Receivable[]; caption: string; empty: string; horizon?: boolean }) {
  const columns: Column<Receivable>[] = [
    {
      key: 'stay',
      label: 'Séjour',
      render: (row) => (
        <a href={row.url} {...OPEN_STAY}>
          {row.name}
        </a>
      ),
    },
    { key: 'dates', label: 'Dates', render: (row) => row.dates },
    {
      key: 'due',
      label: 'Attendu le',
      render: (row) => (
        <>
          {row.due} {horizon && row.beyond && <Badge>Hors horizon</Badge>}
        </>
      ),
    },
    { key: 'amount', label: 'Reste dû', align: 'right', mobile: 'aside', render: (row) => <Money cents={row.amountCents} /> },
  ]
  return (
    <Table
      caption={caption}
      rows={rows}
      rowKey={(row) => row.id}
      columns={columns}
      empty={<Empty>{empty}</Empty>}
      totals={{ label: rows.length === 1 ? '1 séjour' : `${rows.length} séjours`, values: { amount: <Money cents={total(rows)} strong /> } }}
    />
  )
}

const total = (rows: { amountCents: number }[]) => rows.reduce((sum, row) => sum + row.amountCents, 0)
