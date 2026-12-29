// COMPTAGES DE CAISSE : chaque comptage avec l'écart tel qu'il était ce jour-là.
// Rendu par `Finance::CashCountsController#index`.
import { Head, Link } from '@inertiajs/react'

import { Amount, parts } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, Empty, Money, PageHeader, Status, Table, type Column } from '../../../components/ui'

type Count = {
  id: number
  date: string
  draft: boolean
  countedCents: number
  expectedCents: number
  expectedDetail: string
  differenceCents: number
  resolution: string | null
  comment: string | null
  by: string | null
  urls: { adjustment: string | null; edit: string | null }
}

export type Props = { guide: GuideProps; counts: Count[]; urls: { sheet: string; new: string } }

export default function Index({ guide, counts, urls }: Props) {
  return (
    <>
      <Head title="Comptages de caisse" />
      <PageHeader
        dense
        title="Comptages de caisse"
        phrase="L’écart se fige au comptage : il ne bouge plus, même si une ligne arrive après coup."
        crumbs={[{ label: 'Caisse', href: urls.sheet }, { label: 'Comptages' }]}
        actions={
          <>
            <Button href={urls.sheet}>La feuille du mois</Button>
            <Link className="ui-btn ui-btn-p" href={urls.new}>
              Compter maintenant
            </Link>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Card title="Les comptages" badge={counts.length} sub="Un comptage validé ne se modifie plus. Pour corriger, on en refait un.">
          <Table
            caption="Comptages de caisse"
            rows={counts}
            rowKey={(row) => row.id}
            columns={COLUMNS}
            empty={
              <Empty title="Aucun comptage pour l’instant">
                Vingt secondes suffisent : on vide le tiroir, on tape les quantités, l’écran dit si la caisse est juste.
              </Empty>
            }
          />
        </Card>
      </div>
    </>
  )
}

const COLUMNS: Column<Count>[] = [
  {
    key: 'date',
    label: 'Date',
    render: (row) => (
      <>
        {row.date}
        {row.draft && <Status kind="todo" label="Brouillon" />}
      </>
    ),
  },
  { key: 'counted', label: 'Compté', align: 'right', render: (row) => <Money cents={row.countedCents} /> },
  { key: 'expected', label: 'Théorique', align: 'right', render: (row) => <Amount cents={row.expectedCents} detail={row.expectedDetail} /> },
  {
    key: 'difference',
    label: 'Écart',
    align: 'right',
    mobile: 'aside',
    render: (row) => (row.differenceCents === 0 ? <Status kind="ok" label="Juste" /> : <Amount cents={row.differenceCents} detail={parts('Écart', [['Compté', row.countedCents], ['Théorique', row.expectedCents, row.expectedDetail, 'minus']], row.date)} signed strong />),
  },
  {
    key: 'resolution',
    label: 'Suite donnée',
    render: (row) =>
      row.differenceCents === 0 ? (
        '—'
      ) : (
        <>
          {row.resolution}
          {row.comment && <small className="ui-xp-sub">{row.comment}</small>}
          {row.urls.adjustment && (
            <small className="ui-xp-sub">
              <a href={row.urls.adjustment}>Voir l’écriture d’ajustement</a>
            </small>
          )}
          {row.urls.edit && (
            <small className="ui-xp-sub">
              <Link href={row.urls.edit}>Reprendre ce comptage</Link>
            </small>
          )}
        </>
      ),
  },
  { key: 'by', label: 'Par', render: (row) => row.by ?? '—' },
]
