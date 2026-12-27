// CALENDRIER DES RÉCOLTES : ce qui se cueille au domaine, mois par mois.
// Rendu par `HarvestCalendarController#index` (`Maps::HarvestCalendarProps`).
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { PartDot } from '../../components/map/Harvest'
import { PlantRows } from '../../components/map/PlantRows'
import type { PlantRef } from '../../components/map/types'
import { YearStrip } from '../../components/map/YearStrip'
import { Card, Disclosure, Empty, FilterBar, PageHeader, SearchableSelect, Segmented, visitWithParam, type Segment, type SelectOption } from '../../components/ui'

export type HarvestGroup = { key: string; title: string; part: string; plants: PlantRef[] }

export type Props = {
  months: { number: number; name: string; abbr: string; count: number; groups: HarvestGroup[] }[]
  currentMonth: number
  parts: Segment[]
  partLabels: SelectOption[]
  zones: SelectOption[]
  zone: string | null
}

export default function Index({ months, currentMonth, parts, partLabels, zones, zone }: Props) {
  const [chosen, setChosen] = useState(currentMonth)
  const month = months[chosen - 1]
  const now = months[currentMonth - 1].count
  // Rangé par partie : on part cueillir des fruits, pas « du pommier ».
  const byPart = partLabels
    .map(({ value, label }) => ({ part: String(value), label, groups: month.groups.filter((group) => group.part === value) }))
    .filter(({ groups }) => groups.length > 0)

  return (
    <>
      <Head title="Calendrier des récoltes" />
      <PageHeader
        title="Calendrier des récoltes"
        phrase={now === 0 ? 'Rien à cueillir ce mois-ci.' : `${now} plante${now > 1 ? 's' : ''} à cueillir ce mois-ci.`}
      />
      <div className="ui-stack">
        <FilterBar>
          <Segmented label="Partie récoltée" items={parts} />
          {zones.length > 0 && (
            <div className="ui-mp-pick">
              <SearchableSelect label="Zone" hideLabel placeholder="Toutes les zones" clearable options={zones} value={zone} onChange={(value) => visitWithParam('zone', value)} />
            </div>
          )}
        </FilterBar>
        <YearStrip
          label="Le mois à montrer"
          noun="plante"
          months={months.map(({ groups, ...rest }) => ({
            ...rest,
            marks: [...new Set(groups.map((group) => group.part))].map((part) => <PartDot key={part} part={part} />),
          }))}
          current={currentMonth}
          chosen={chosen}
          onChoose={setChosen}
        />
        {byPart.length === 0 ? (
          <Card title={month.name}>
            <Empty>Rien à récolter ce mois-là.</Empty>
          </Card>
        ) : (
          byPart.map(({ part, label, groups }) => (
            <Card key={part} title={`${label}, ${month.name.toLocaleLowerCase('fr')}`} badge={<PartDot part={part} />}>
              <PlantRows plants={groups.filter(({ plants }) => plants.length === 1).map(({ title, plants }) => ({ ...plants[0], title }))} />
              {groups
                .filter(({ plants }) => plants.length > 1)
                .map(({ key, title, plants }) => (
                  <Disclosure key={key} summary={title} count={plants.length}>
                    <PlantRows plants={plants} />
                  </Disclosure>
                ))}
            </Card>
          ))
        )}
      </div>
    </>
  )
}
