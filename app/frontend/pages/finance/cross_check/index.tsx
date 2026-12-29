// LE CONTRÔLE CROISÉ : les recettes affectées au journal en regard du chiffre
// d'affaires des séjours. L'écart n'est pas une anomalie, et le dire évite de
// partir en chasse pour rien. Rendu par `Finance::CrossCheckController#index`.
import { Head } from '@inertiajs/react'

import { Amount, parts } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { PeriodArrows } from '../../../components/finance/PeriodArrows'
import { Card, Empty, Notice, PageHeader, Stat, Stats, Status, Table, type Column } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type TeamRow = { id: number | null; name: string | null; revenueCents: number; detail: string }

export type Props = {
  guide: GuideProps
  monthLabel: string
  urls: { previous: string; next: string; unallocated: string }
  journalCents: number
  stays: { count: number; cents: number }
  cashedCents: number
  pending: { count: number; cents: number; allCount: number }
  deltaCents: number
  rows: TeamRow[]
  details: { journal: string; stays: string; cashed: string; pending: string }
}

export default function Index({ guide, monthLabel, urls, journalCents, stays, cashedCents, pending, deltaCents, rows, details }: Props) {
  return (
    <>
      <Head title={`Contrôle croisé, ${monthLabel}`} />
      <PageHeader dense title={`Contrôle croisé, ${monthLabel}`} actions={<PeriodArrows unit="Mois" previousUrl={urls.previous} nextUrl={urls.next} />} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Stats label="Les chiffres du mois">
          <Stat label="Recettes au journal" value={<Amount cents={journalCents} detail={details.journal} />} />
          <Stat label="Séjours facturés" value={<Amount cents={stays.cents} detail={details.stays} />} sub={`${stays.count} séjour${stays.count > 1 ? 's' : ''} au départ ce mois-ci`} />
          <Stat label="Paiements encaissés" value={<Amount cents={cashedCents} detail={details.cashed} />} />
          <Stat
            label="Reste à affecter"
            value={pending.count === 0 ? 'Rien' : <Amount cents={pending.cents} detail={details.pending} />}
            sub={
              pending.allCount > 0 && (
                <>
                  {pending.count > 0 && `${pending.count} ligne${pending.count > 1 ? 's' : ''} de ce mois · `}
                  <a href={urls.unallocated}>{pending.allCount > pending.count ? `${pending.allCount} au total, tous mois confondus` : 'Les affecter'}</a>
                </>
              )
            }
          />
        </Stats>
        <Notice title={`Écart entre facturé et ventilé : ${formatCents(deltaCents)}`}>
          <Amount
            cents={deltaCents}
            label="Voir le calcul de l’écart"
            detail={parts('Écart entre facturé et ventilé', [['Séjours facturés', stays.cents, details.stays], ['Recettes au journal', journalCents, details.journal, 'minus']])}
          />{' '}
          :          les deux chiffres ne mesurent pas la même chose. Le journal, c’est l’argent encaissé et ventilé ; les séjours, c’est ce qui a été facturé. L’écart, c’est ce qui reste à
          encaisser plus ce qui reste à affecter, pas une erreur en soi.
          {pending.count > 0 && ` Dont ${formatCents(pending.cents)} de lignes bancaires pas encore affectées.`}
        </Notice>
        <Card title="Recettes affectées par pôle">
          <Table
            caption={`Recettes au journal de ${monthLabel}, par pôle`}
            columns={COLUMNS}
            rows={rows}
            rowKey={(row) => row.id ?? 'aucun'}
            totals={{ label: 'Total', values: { revenue: <Amount cents={journalCents} detail={details.journal} strong /> } }}
            empty={<Empty title="Aucune recette comptabilisée sur ce mois">Les recettes arrivent ici une fois leurs lignes affectées.</Empty>}
          />
        </Card>
      </div>
    </>
  )
}

const COLUMNS: Column<TeamRow>[] = [
  { key: 'team', label: 'Pôle', render: (row) => (row.name ? <b>{row.name}</b> : <Status kind="todo" label="Non affecté à un pôle" />) },
  { key: 'revenue', label: 'Recettes au journal', align: 'right', mobile: 'aside', render: (row) => <Amount cents={row.revenueCents} detail={row.detail} /> },
]
