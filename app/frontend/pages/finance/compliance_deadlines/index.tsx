// L'ÉCHÉANCIER COMPTABLE : le retard d'abord, puis le mois qui vient, puis le
// reste de l'horizon ; ce qui est fait reste trois mois en bas, pour mémoire.
// Rendu par `Finance::ComplianceDeadlinesController#index`.
import { Head, Link } from '@inertiajs/react'

import type { DeadlineRow } from '../../../components/finance/deadline'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Badge, Button, Card, Empty, PageHeader, Segmented, Status, Table, type Column, type Segment } from '../../../components/ui'

type Group = { key: 'late' | 'soon' | 'later' | 'recent'; title: string; rows: DeadlineRow[] }

export type Props = { guide: GuideProps; entities: Segment[]; groups: Group[]; urls: { obligations: string; newObligation: string } }

export default function Index({ guide, entities, groups, urls }: Props) {
  return (
    <>
      <Head title="Échéancier" />
      <PageHeader
        dense
        title="Échéancier"
        phrase="Ce que la loi demande, et pour quand."
        actions={
          <>
            <Link className="ui-btn" href={urls.obligations}>
              Obligations
            </Link>
            <Link className="ui-btn ui-btn-p" href={urls.newObligation}>
              Nouvelle obligation
            </Link>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Segmented label="Structure" items={entities} />
        {groups.length === 0 && (
          <Empty title="Aucune échéance">Décris une obligation, « la TVA de la SRL, chaque trimestre » : ses échéances apparaîtront ici.</Empty>
        )}
        {groups.map((group) => (
          <Card key={group.key} title={group.title} badge={group.rows.length}>
            <Table caption={group.title} rows={group.rows} rowKey={(row) => row.id} columns={COLUMNS} />
          </Card>
        ))}
      </div>
    </>
  )
}

const COLUMNS: Column<DeadlineRow>[] = [
  {
    key: 'title',
    label: 'Échéance',
    render: (row) => (
      <>
        <Link className="ui-row-t" href={row.url}>
          {row.title}
        </Link>
        <small className="ui-xp-sub">{row.entity}</small>
      </>
    ),
  },
  {
    key: 'date',
    label: 'Date limite',
    render: (row) => (
      <>
        {row.date}
        {row.timing && <small className={row.late ? 'ui-xp-sub ui-acc-late' : 'ui-xp-sub'}>{row.timing}</small>}
      </>
    ),
  },
  {
    key: 'status',
    label: 'État',
    mobile: 'bare',
    render: (row) => (
      <>
        <Status kind={row.status.kind} label={row.status.label} /> {row.payment && <Badge tone="blue">{row.payment}</Badge>}
      </>
    ),
  },
  {
    key: 'gestures',
    label: 'Gestes',
    hideLabel: true,
    actions: true,
    align: 'right',
    render: (row) => (
      <span className="ui-bk-gestures">
        {row.encodeUrl && (
          <Button small href={row.encodeUrl}>
            Encoder la facture
          </Button>
        )}
        {row.doneUrl && row.startUrl && (
          <ActionButton small variant="ghost" href={row.startUrl}>
            En cours
          </ActionButton>
        )}
        {row.doneUrl && (
          <ActionButton small icon="check" href={row.doneUrl}>
            Fait
          </ActionButton>
        )}
      </span>
    ),
  },
]
