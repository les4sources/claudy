// Reporting › Finances : le chiffre d'affaires de l'accueil mois par mois,
// l'occupation des lieux, la répartition de l'année, l'origine des réservations
// et le coworking. Données : `Reports::OverviewProps`.
import { Head } from '@inertiajs/react'

import { DayStrip, StripKey, type StripDay } from '../../components/reports/DayStrip'
import { Donut } from '../../components/reports/Donut'
import type { LegendRow } from '../../components/reports/ChartLegend'
import { StackedBars, type Serie } from '../../components/reports/StackedBars'
import { formatNumber, plural, shareOf, shortEuros } from '../../components/reports/scale'
import { monthRow, YearChoice, type Month, type YearProps } from '../../components/reports/year'
import { Card, Empty, Money, PageHeader, Stat, Stats, Table } from '../../components/ui'

type RevenueMonth = Month & { lodgingCents: number; spaceCents: number; kitchenCents: number; beds: number }
type Place = { id: number; name: string; url?: string; months: { days: StripDay[]; rate: number; revenueCents?: number }[] }

export type Props = YearProps & {
  months: RevenueMonth[]
  lodgings: Place[]
  spaces: Place[]
  lodgingSeries: Serie[]
  activitySlices: LegendRow[]
  origins: { label: string; hint: string; amountCents: number }[]
  coworking: { activePacks: number; daysRemaining: number; months: (Month & { days: number; revenueCents: number })[] }
}

function total<T>(rows: T[], read: (row: T) => number): number {
  return rows.reduce((sum, row) => sum + read(row), 0)
}

export default function Index({ months, lodgings, spaces, lodgingSeries, activitySlices, origins, coworking, ...years }: Props) {
  const { year } = years
  const lodgingCents = total(months, (month) => month.lodgingCents)
  const spaceCents = total(months, (month) => month.spaceCents)
  const kitchenCents = total(months, (month) => month.kitchenCents)
  const allCents = lodgingCents + spaceCents + kitchenCents
  const beds = total(months, (month) => month.beds)
  const originCents = total(origins, (origin) => origin.amountCents)
  const coworkingDays = total(coworking.months, (month) => month.days)
  const coworkingCents = total(coworking.months, (month) => month.revenueCents)

  return (
    <>
      <Head title={`Reporting ${year}`} />
      <PageHeader over="Reporting" title={`Finances de l’accueil · ${year}`} phrase={<>L’accueil fait <Money cents={allCents} /> sur l’année.</>} actions={<YearChoice {...years} />} />

      <div className="ui-stack">
        <Stats label={`Chiffre d’affaires ${year}`}>
          <Stat label="Hébergements" value={<Money cents={lodgingCents} />} sub={`${shareOf(lodgingCents, allCents)} de l’accueil`} />
          <Stat label="Espaces" value={<Money cents={spaceCents} />} sub={`${shareOf(spaceCents, allCents)} de l’accueil`} />
          <Stat label="Cuisine" value={<Money cents={kitchenCents} />} sub={`${shareOf(kitchenCents, allCents)} de l’accueil`} />
          <Stat label="Lits occupés" value={formatNumber(beds)} sub="une personne, une nuit" />
        </Stats>

        <Card title="Mois par mois" sub="Réservations confirmées, au mois de l’arrivée. La cuisine compte au jour de la prestation.">
          <Table
            caption={`Chiffre d’affaires de l’accueil en ${year}`}
            rows={months}
            rowKey={(month) => month.month}
            rowClass={monthRow}
            columns={[
              { key: 'month', label: 'Mois', render: (month) => month.label },
              { key: 'lodging', label: 'Hébergements', align: 'right', render: (month) => <Money cents={month.lodgingCents} /> },
              { key: 'space', label: 'Espaces', align: 'right', render: (month) => <Money cents={month.spaceCents} /> },
              { key: 'kitchen', label: 'Cuisine', align: 'right', render: (month) => <Money cents={month.kitchenCents} /> },
              { key: 'beds', label: 'Lits occupés', align: 'right', render: (month) => formatNumber(month.beds) },
              { key: 'total', label: 'Total accueil', align: 'right', mobile: 'aside', render: (month) => <Money strong cents={month.lodgingCents + month.spaceCents + month.kitchenCents} /> },
            ]}
            totals={{
              label: `Total ${year}`,
              values: {
                lodging: <Money cents={lodgingCents} />,
                space: <Money cents={spaceCents} />,
                kitchen: <Money cents={kitchenCents} />,
                beds: formatNumber(beds),
                total: <Money strong cents={allCents} />,
              },
            }}
          />
        </Card>

        <Card title="Occupation des lieux" sub="Un trait par jour. Sous chaque mois, la part de jours occupés, et pour un hébergement son revenu.">
          <Occupation title="Hébergements" places={lodgings} months={months} />
          <Occupation title="Espaces" places={spaces} months={months} />
          <StripKey />
        </Card>

        <Card title="Revenus par hébergement">
          <StackedBars series={lodgingSeries} year={year} />
        </Card>

        <Card title="Répartition du chiffre d’affaires">
          <Donut slices={activitySlices} year={year} />
        </Card>

        <Card title="Origine des réservations" sub="Hébergements seulement.">
          <Table
            caption={`Revenus d’hébergement par origine en ${year}`}
            rows={origins}
            rowKey={(origin) => origin.label}
            empty={<Empty>Aucune réservation confirmée en {year}.</Empty>}
            columns={[
              {
                key: 'origin',
                label: 'Origine',
                render: (origin) => (
                  <>
                    <b>{origin.label}</b>
                    <small className="block ui-small ui-muted">{origin.hint}</small>
                  </>
                ),
              },
              { key: 'share', label: 'Part', align: 'right', render: (origin) => shareOf(origin.amountCents, originCents) },
              { key: 'amount', label: 'Montant', align: 'right', mobile: 'aside', render: (origin) => <Money cents={origin.amountCents} /> },
            ]}
          />
        </Card>

        <Card title="Coworking" sub="À part de l’accueil : il ne passe pas par un séjour.">
          <Stats label={`Coworking ${year}`}>
            <Stat label="Packs actifs" value={coworking.activePacks} sub={`${plural(coworking.daysRemaining, 'journée')} en réserve`} />
            <Stat label={`Occupation ${year}`} value={coworkingDays} sub="journées de bureau réservées" />
            <Stat label={`Chiffre d’affaires ${year}`} value={<Money cents={coworkingCents} />} sub="packs payés, au mois de l’achat" />
          </Stats>
          <div className="mt-4">
            <Table
              caption={`Coworking en ${year}`}
              rows={coworking.months}
              rowKey={(month) => month.month}
              rowClass={monthRow}
              columns={[
                { key: 'month', label: 'Mois', render: (month) => month.label },
                { key: 'days', label: 'Journées réservées', align: 'right', render: (month) => month.days },
                { key: 'revenue', label: 'Chiffre d’affaires', align: 'right', mobile: 'aside', render: (month) => <Money cents={month.revenueCents} /> },
              ]}
              totals={{ label: `Total ${year}`, values: { days: coworkingDays, revenue: <Money strong cents={coworkingCents} /> } }}
            />
          </div>
        </Card>
      </div>
    </>
  )
}

function Occupation({ title, places, months }: { title: string; places: Place[]; months: Month[] }) {
  if (places.length === 0) return null
  return (
    <div className="rp-occ">
      <Table
        caption={`Occupation : ${title.toLowerCase()}`}
        rows={places}
        rowKey={(place) => place.id}
        columns={[
          { key: 'name', label: title, render: (place) => (place.url ? <a href={place.url}>{place.name}</a> : place.name) },
          ...months.map((month, index) => ({
            key: `m${month.month}`,
            label: month.label,
            render: (place: Place) => {
              const cell = place.months[index]
              return (
                <span className="rp-occ-c">
                  <DayStrip days={cell.days} />
                  <span>{cell.rate} %</span>
                  {cell.revenueCents !== undefined && cell.revenueCents > 0 && <small>{shortEuros(cell.revenueCents)}</small>}
                </span>
              )
            },
          })),
        ]}
      />
    </div>
  )
}
