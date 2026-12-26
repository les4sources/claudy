// Reporting › Activités : réservations, participants, chiffre d'affaires et
// rémunération des porteurs. Données : `Reports::ActivitiesProps`.
import { Head } from '@inertiajs/react'

import { formatNumber, plural } from '../../components/reports/scale'
import { monthRow, YearChoice, type Month, type YearProps } from '../../components/reports/year'
import { Badge, Card, Empty, Money, PageHeader, Stat, Stats, Table, type Column } from '../../components/ui'

type Totals = { bookings: number; participants: number; average: number; revenueCents: number; carrierCents: number; marginCents: number; missingFee: number }
type Experience = { id: number | null; name: string; color: string; carriers: string | null; url: string | null; share: number; totals: Totals }

export type Props = YearProps & {
  totals: Totals
  pending: Totals
  outcomes: { held: number; noShow: number; toDeclare: number; upcoming: number }
  experiences: Experience[]
  months: (Month & { totals: Totals })[]
  outcomesUrl: string
}

// Les colonnes communes aux deux tableaux ; la moyenne et le chiffre
// d'affaires, où ils diffèrent, restent dans chacun.
const counts = <T extends { totals: Totals }>(): Column<T>[] => [
  { key: 'bookings', label: 'Réservations', align: 'right', render: (row) => row.totals.bookings },
  { key: 'participants', label: 'Participants', align: 'right', render: (row) => formatNumber(row.totals.participants) },
]
const margin = <T extends { totals: Totals }>(): Column<T> => ({ key: 'margin', label: 'Reste aux 4 Sources', align: 'right', render: (row) => <Money cents={row.totals.marginCents} /> })

export default function Activities({ totals, pending, outcomes, experiences, months, outcomesUrl, ...years }: Props) {
  const { year } = years
  const foot = {
    bookings: totals.bookings,
    participants: formatNumber(totals.participants),
    average: formatNumber(totals.average),
    revenue: <Money strong cents={totals.revenueCents} />,
    carriers: <Money cents={totals.carrierCents} />,
    margin: <Money strong cents={totals.marginCents} />,
  }

  return (
    <>
      <Head title={`Activités ${year}`} />
      <PageHeader
        over="Reporting"
        title={`Activités · ${year}`}
        phrase={totals.bookings === 0 ? `Aucune activité confirmée en ${year}.` : <>{plural(totals.bookings, 'réservation confirmée', 'réservations confirmées')} pour <Money cents={totals.revenueCents} />.</>}
        actions={<YearChoice {...years} />}
      />

      <div className="ui-stack">
        <Stats label={`Activités ${year}`}>
          <Stat label="Participants" value={formatNumber(totals.participants)} sub={`${formatNumber(totals.average)} en moyenne par réservation`} />
          <Stat label="Chiffre d’affaires" value={<Money cents={totals.revenueCents} />} sub="facturé sur les séjours" />
          <Stat label="Porteurs" value={<Money cents={totals.carrierCents} />} sub={<>Reste <Money cents={totals.marginCents} /> aux 4 Sources</>} />
          <Stat
            label="À valider"
            value={pending.bookings}
            sub={pending.bookings > 0 ? <>{plural(pending.participants, 'personne')}, <Money cents={pending.revenueCents} /> hors total</> : 'rien en attente du porteur'}
          />
        </Stats>

        {totals.bookings > 0 && (
          <p className="flex flex-wrap gap-2">
            <Badge tone="green">{outcomes.held} {outcomes.held > 1 ? 'ont' : 'a'} eu lieu</Badge>
            {outcomes.noShow > 0 && (
              <Badge tone="red">
                {outcomes.noShow} n’{outcomes.noShow > 1 ? 'ont' : 'a'} pas eu lieu, toujours facturée{outcomes.noShow > 1 ? 's' : ''}
              </Badge>
            )}
            {outcomes.toDeclare > 0 && (
              <a href={outcomesUrl}>
                <Badge tone="yellow">{plural(outcomes.toDeclare, 'tenue')} à déclarer</Badge>
              </a>
            )}
            {outcomes.upcoming > 0 && <Badge>{outcomes.upcoming} à venir</Badge>}
          </p>
        )}

        <Card title="Par activité" badge={experiences.length || undefined}>
          <Table
            caption={`Activités confirmées en ${year}`}
            rows={experiences}
            rowKey={(row) => row.id ?? row.name}
            empty={<Empty>Aucune activité confirmée en {year}.</Empty>}
            columns={[
              {
                key: 'name',
                label: 'Activité',
                render: (row) => (
                  <>
                    <span className="inline-flex items-center gap-2">
                      <span className="ui-swatch" style={{ background: row.color }} aria-hidden="true" />
                      {row.url ? <a href={row.url}>{row.name}</a> : <span className="ui-muted">{row.name}</span>}
                    </span>
                    {row.carriers && <small className="block ui-small ui-muted">Portée par {row.carriers}</small>}
                  </>
                ),
              },
              ...counts<Experience>(),
              { key: 'average', label: 'Moyenne', align: 'right', render: (row) => formatNumber(row.totals.average) },
              {
                key: 'revenue',
                label: 'Chiffre d’affaires',
                align: 'right',
                mobile: 'aside',
                render: (row) => (
                  <>
                    <Money strong cents={row.totals.revenueCents} />
                    <small className="block ui-small ui-muted">{formatNumber(row.share)} %</small>
                  </>
                ),
              },
              {
                key: 'share',
                label: 'Part du chiffre d’affaires',
                hideLabel: true,
                mobile: 'hide',
                render: (row) => (
                  <span className="ui-bar rp-share" aria-hidden="true">
                    <i style={{ width: `${row.share}%`, background: row.color }} />
                  </span>
                ),
              },
              {
                key: 'carriers',
                label: 'Porteurs',
                align: 'right',
                render: (row) => (
                  <>
                    <Money cents={row.totals.carrierCents} />
                    {row.totals.missingFee > 0 && <small className="block ui-small text-[color:var(--ui-warn-ink)]">{row.totals.missingFee} sans montant</small>}
                  </>
                ),
              },
              margin(),
            ]}
            totals={{ label: 'Total', values: foot }}
          />
        </Card>

        <Card title="Mois par mois">
          <Table
            caption={`Activités par mois en ${year}`}
            rows={months}
            rowKey={(row) => row.month}
            rowClass={monthRow}
            columns={[
              { key: 'month', label: 'Mois', render: (row) => row.label },
              ...counts<Props['months'][number]>(),
              { key: 'revenue', label: 'Chiffre d’affaires', align: 'right', mobile: 'aside', render: (row) => <Money strong cents={row.totals.revenueCents} /> },
              { key: 'carriers', label: 'Porteurs', align: 'right', render: (row) => <Money cents={row.totals.carrierCents} /> },
              margin(),
            ]}
            totals={{ label: 'Total', values: foot }}
          />
          <p className="mt-3 ui-small ui-muted">
            Réservations confirmées par le porteur, à la date du créneau, hors séjours annulés. Le chiffre d’affaires suit le barème de l’activité (forfait et prix par personne), comme le total du séjour.
            « Porteurs » : la rémunération figée à la confirmation de chaque réservation.
          </p>
        </Card>
      </div>
    </>
  )
}
