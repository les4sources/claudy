// La page d'un hébergement dans le Reporting : occupation et revenus de
// l'année, mois par mois. Données : `Reports::LodgingProps`.
import { Head } from '@inertiajs/react'

import { DayStrip, StripKey, type StripDay } from '../../components/reports/DayStrip'
import { formatNumber, plural } from '../../components/reports/scale'
import { monthRow, YearChoice, type Month, type YearProps } from '../../components/reports/year'
import { Card, Money, PageHeader, Stat, Stats, Table, type Column } from '../../components/ui'

type Figures = {
  bookings: number
  people: number
  rate: number
  weekendRate: number
  revenueCents: number
  nightCents: number
  bookingCents: number
  nights: number
  groupSize: number
  beds: number
  bedCents: number
}
type LodgingMonth = Month & { days: StripDay[]; agendaUrl: string; figures: Figures }

export type Props = YearProps & { lodging: { id: number; name: string }; months: LodgingMonth[]; totals: Figures; overviewUrl: string }

const none = <span className="ui-muted">—</span>
const FIGURES: { key: string; label: string; render: (figures: Figures) => React.ReactNode }[] = [
  { key: 'bookings', label: 'Réservations', render: (f) => f.bookings || none },
  { key: 'people', label: 'Hébergés', render: (f) => (f.people ? formatNumber(f.people) : none) },
  { key: 'rate', label: 'Occupé', render: (f) => `${f.rate} %` },
  { key: 'weekend', label: 'Week-ends', render: (f) => `${f.weekendRate} %` },
  { key: 'night', label: 'Par nuit', render: (f) => <Money cents={f.nightCents} /> },
  { key: 'booking', label: 'Par séjour', render: (f) => <Money cents={f.bookingCents} /> },
  { key: 'nights', label: 'Durée', render: (f) => (f.nights ? plural(f.nights, 'nuit') : none) },
  { key: 'group', label: 'Groupe', render: (f) => (f.groupSize ? `${f.groupSize} pers.` : none) },
  { key: 'beds', label: 'Lits', render: (f) => (f.beds ? formatNumber(f.beds) : none) },
  { key: 'bed', label: 'Par lit', render: (f) => <Money cents={f.bedCents} /> },
]

export default function Lodging({ lodging, months, totals, overviewUrl, ...years }: Props) {
  const { year } = years
  const columns: Column<LodgingMonth>[] = [
    { key: 'month', label: 'Mois', render: (month) => <a href={month.agendaUrl}>{month.label}</a> },
    { key: 'days', label: 'Jours', render: (month) => <DayStrip days={month.days} />, mobile: 'bare' },
    ...FIGURES.map(({ key, label, render }) => ({ key, label, align: 'right' as const, render: (month: LodgingMonth) => render(month.figures) })),
  ]

  return (
    <>
      <Head title={`${lodging.name} ${year}`} />
      <PageHeader
        crumbs={[{ label: 'Reporting', href: overviewUrl }, { label: lodging.name }]}
        title={`${lodging.name} · ${year}`}
        phrase={totals.bookings === 0 ? `Aucune réservation confirmée en ${year}.` : <>Occupé {totals.rate} % de l’année, {totals.weekendRate} % des week-ends.</>}
        actions={<YearChoice {...years} />}
      />
      <div className="ui-stack">
        <Stats label={`${lodging.name} en ${year}`}>
          <Stat label="Revenus" value={<Money cents={totals.revenueCents} />} sub={plural(totals.bookings, 'réservation confirmée', 'réservations confirmées')} />
          <Stat label="Personnes hébergées" value={formatNumber(totals.people)} sub={`${formatNumber(totals.beds)} lits occupés`} />
          <Stat label="Revenu par nuit" value={<Money cents={totals.nightCents} />} sub={<><Money cents={totals.bookingCents} /> par réservation</>} />
          <Stat label="Revenu par lit occupé" value={<Money cents={totals.bedCents} />} sub="une personne, une nuit" />
        </Stats>
        <Card title="Occupation et revenus" sub="Les montants, la durée et le groupe sont des moyennes par mois d’arrivée. Un week-end, ce sont les nuits du vendredi et du samedi.">
          <div className="rp-lodging">
            <Table
              caption={`Occupation et revenus de ${lodging.name} en ${year}`}
              columns={columns}
              rows={months}
              rowKey={(month) => month.month}
              rowClass={monthRow}
              totals={{ label: `Année ${year}`, values: Object.fromEntries(FIGURES.map(({ key, render }) => [key, render(totals)])) }}
            />
          </div>
          <StripKey />
        </Card>
      </div>
    </>
  )
}
