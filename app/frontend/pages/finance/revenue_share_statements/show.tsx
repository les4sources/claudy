// UN RELEVÉ DE PARTAGE : un brouillon qu'on relit, puis un document figé, émis
// et payé. Rendu par `Finance::RevenueShareStatementsController#show`.
import { Head } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import {
  ActionButton,
  Badge,
  Button,
  Card,
  Code,
  CopyButton,
  Empty,
  Facts,
  Money,
  Notice,
  PageHeader,
  Status,
  Table,
  type Column,
  type Fact,
  type StatusKind,
} from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Line = { id: number; dates: string | null; label: string; kind: string; adjustment: boolean; cents: number }
type Excluded = { id: number; dates: string | null; name: string; reason: string; cents: number }

export type Props = {
  guide: GuideProps
  statement: {
    lodging: string
    period: string
    dates: string
    reference: string
    stage: 'draft' | 'issued' | 'paid'
    status: { kind: StatusKind; label: string }
    baseCents: number
    shareCents: number
    sharePercent: number
    beneficiary: string
    issuedOn: string | null
    sent: boolean
    paidOn: string | null
  }
  lines: Line[]
  excluded: Excluded[]
  urls: { index: string; agreement: string; self: string; issue: string; markPaid: string; publicPage: string | null }
}

export default function Show({ guide, statement, lines, excluded, urls }: Props) {
  const { stage, lodging, period } = statement
  return (
    <>
      <Head title={`Relevé ${period}, ${lodging}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Partages de revenus', href: urls.index }, { label: lodging, href: urls.agreement }, { label: period }]}
        title={`Relevé ${period}, ${lodging}`}
        tags={<Status {...statement.status} />}
        phrase={`${formatCents(statement.shareCents)} pour ${statement.beneficiary}`}
        actions={
          <>
            {urls.publicPage && (
              <Button href={urls.publicPage} external icon="external">
                La page du bénéficiaire
              </Button>
            )}
            {stage === 'draft' && (
              <>
                <ActionButton
                  href={urls.self}
                  method="delete"
                  variant="ghost"
                  icon="trash"
                  confirm={{ title: 'Supprimer ce brouillon ?', text: 'Tu pourras le générer à nouveau.', confirmLabel: 'Supprimer le brouillon', danger: true }}
                >
                  Supprimer le brouillon
                </ActionButton>
                <ActionButton
                  href={urls.issue}
                  variant="primary"
                  confirm={{ title: 'Émettre ce relevé ?', text: 'Les montants se figent, l’écriture est passée et le mail part.', confirmLabel: 'Émettre le relevé' }}
                >
                  Émettre le relevé
                </ActionButton>
              </>
            )}
            {stage === 'issued' && (
              <ActionButton
                href={urls.markPaid}
                method="patch"
                confirm={{ title: 'Le virement est parti ?', text: 'Le relevé passera à « Payé », daté d’aujourd’hui.', confirmLabel: 'Marquer payé' }}
              >
                Marquer payé
              </ActionButton>
            )}
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {stage === 'draft' && (
          <Notice title="Brouillon : relis les lignes">
            À l’émission, les montants se figent et l’écriture part au journal des achats. Une réservation modifiée après coup ne réécrit pas ce relevé : l’écart revient au suivant, en
            régularisation.
          </Notice>
        )}
        <div className="ui-bk-split">
          <div className="ui-stack">
            <Card title="Les lignes retenues">
              <Table
                caption="Les réservations retenues"
                rows={lines}
                rowKey={(line) => line.id}
                columns={LINES}
                totals={{ label: 'Base', values: { cents: <Money cents={statement.baseCents} strong /> } }}
                empty={<Empty>Aucune réservation retenue sur cette période.</Empty>}
              />
            </Card>
            {excluded.length > 0 && (
              <Card title="Écartées, et pourquoi">
                <Table caption="Les réservations écartées" rows={excluded} rowKey={(item) => item.id} columns={EXCLUDED} />
              </Card>
            )}
          </div>
          <Card title="Le relevé">
            <Facts items={facts(statement)} />
          </Card>
        </div>
      </div>
    </>
  )
}

function facts(statement: Props['statement']): Fact[] {
  return [
    { label: 'Période', value: statement.dates },
    { label: 'Base', value: <Money cents={statement.baseCents} /> },
    { label: `Part reversée (${statement.sharePercent} %)`, value: <Money cents={statement.shareCents} strong /> },
    {
      label: 'Communication',
      value: (
        <>
          <Code>{statement.reference}</Code> <CopyButton text={statement.reference} />
        </>
      ),
    },
    ...(statement.issuedOn ? [{ label: 'Émis le', value: `${statement.issuedOn}${statement.sent ? ', envoyé par email' : ', pas envoyé'}` }] : []),
    ...(statement.paidOn ? [{ label: 'Payé le', value: statement.paidOn }] : []),
  ]
}

const LINES: Column<Line>[] = [
  { key: 'label', label: 'Client', render: (line) => <b>{line.label}</b> },
  { key: 'dates', label: 'Dates', render: (line) => line.dates ?? '—' },
  { key: 'kind', label: 'Nature', mobile: 'bare', render: (line) => <Badge tone={line.adjustment ? 'yellow' : 'neutral'}>{line.kind}</Badge> },
  { key: 'cents', label: 'Montant', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.cents} /> },
]

const EXCLUDED: Column<Excluded>[] = [
  { key: 'name', label: 'Réservation', render: (item) => <b>{item.name}</b> },
  { key: 'dates', label: 'Dates', render: (item) => item.dates ?? '—' },
  { key: 'reason', label: 'Raison', render: (item) => item.reason },
  { key: 'cents', label: 'Montant encodé', align: 'right', mobile: 'aside', render: (item) => <Money cents={item.cents} /> },
]
