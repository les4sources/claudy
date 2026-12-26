// La charge d'un membre face à ce qu'il peut donner (16h par semaine, deux jours
// de travail), l'estimé à côté du réel.
import { hours, roughHours } from '../../utils/hours'
import { Card, ProgressBar, SplitBar, Stat, Stats } from '../ui'
import { LOAD, plural } from './parts'
import type { LoadState } from './types'

export type MemberLoad = {
  engaged: number
  actual: number
  available: number
  percent: number
  state: LoadState
  rituals: number
  oneOffs: number
  others: number
  economic: number
  economicActual: number
  weekNumber: number
  weeksTotal: number
  weeksLeft: number
  weeklyPace: number | null
  paceOver: boolean
}

export function Load({ load }: { load: MemberLoad }) {
  const { engaged, actual, available, percent, state, economic, economicActual, weeklyPace } = load
  const { tone, label } = LOAD[state]
  return (
    <Card title="Charge du cycle" sub={`Semaine ${load.weekNumber} sur ${load.weeksTotal}, encore ${plural(load.weeksLeft, 'semaine')}.`}>
      <div className="cy-load">
        <Stats label="Heures du cycle">
          <Stat label="Engagées" value={hours(engaged)} sub="Ce qui reste à faire" />
          <Stat label="Réalisées" value={hours(actual)} sub="Heures réelles notées" />
          <Stat label="Disponibles" value={roughHours(available)} sub="16h par semaine" />
          {economic > 0 && <Stat label="Économiques" value={hours(economic)} sub={economicActual > 0 ? `${hours(economicActual)} réel, hors budget d’heures` : 'Hors budget d’heures'} />}
        </Stats>
        <ProgressBar label="Part du temps disponible déjà engagée" value={engaged} max={available} tone={tone} text={`${label} : ${percent} % du temps disponible`} />
        {engaged > 0 && (
          <SplitBar
            label="Heures engagées"
            segments={[
              { label: 'Rituelles', value: load.rituals, text: hours(load.rituals), tone: 'blue' },
              { label: 'Ponctuelles', value: load.oneOffs, text: hours(load.oneOffs), tone: 'green' },
              { label: 'Autres', value: load.others, text: hours(load.others), tone: 'grey' },
            ]}
          />
        )}
        {weeklyPace !== null && weeklyPace > 0 && (
          <p className={`cy-pace${load.paceOver ? ' is-over' : ''}`}>
            Pour tout finir : <strong>{roughHours(weeklyPace)} par semaine</strong>
            {load.paceOver && ', plus que tes 16h'}
          </p>
        )}
      </div>
    </Card>
  )
}
