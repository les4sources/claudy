import { SUN_HOURS, type SunDate, type SunMode } from '../../../utils/map_relief_engine'
import { formatHour, formatHours } from '../../../utils/map_relief_format'
import { Button } from '../../ui'
import { Choice, Part, Slider, type Option } from './controls'
import type { ReliefView } from './useReliefEngine'

const MODES: Option<SunMode>[] = [
  { value: 'off', label: 'Éteint' },
  { value: 'instant', label: 'Ombres' },
  { value: 'hours', label: 'Heures' },
]
const DATES: Option<SunDate>[] = [
  { value: '12-21', label: '21 décembre' },
  { value: '03-20', label: '20 mars' },
  { value: '06-21', label: '21 juin' },
  { value: 'today', label: 'Aujourd’hui' },
]

// Le soleil : l'ombre à une heure donnée, ou les heures de soleil direct d'une
// journée, calculées sur les arbres et les toits.
export function SunPane({ state, act }: ReliefView) {
  const { settings, sun } = state
  return (
    <Part>
      <Choice label="Montrer" options={MODES} value={settings.sunMode} onChoose={(mode) => act((relief) => relief.setSunMode(mode))} />
      <Choice label="Jour" columns={2} options={DATES} value={settings.sunDate} onChoose={(date) => act((relief) => relief.setSunDate(date))} />
      {settings.sunMode === 'instant' && (
        <Slider
          label="Heure"
          reading={formatHour(settings.sunHour)}
          {...SUN_HOURS}
          step={5}
          value={settings.sunHour}
          onChange={(minutes) => act((relief) => relief.setSunHour(minutes))}
        />
      )}
      <Button small icon="sun" onClick={() => act((relief) => relief.toggleDay())}>
        {sun.playing ? 'Arrêter' : 'Faire passer la journée'}
      </Button>
      {settings.sunMode === 'hours' && sun.daylight !== null && (
        <div className="ui-rl-ramp">
          <i />
          <span>0 h</span>
          <span>{formatHours(sun.daylight)}</span>
        </div>
      )}
      {sun.status && (
        <p className="ui-hint" role="status">
          {sun.status}
        </p>
      )}
      {settings.sunMode === 'hours' && (
        <p className="ui-hint">En forêt, la valeur est celle du sommet des arbres. Le relief au-delà de 150 m autour du domaine n’est pas compté.</p>
      )}
      {!state.hasSurface && <p className="ui-hint is-warn">Sans le modèle de surface, seules les ombres du relief comptent : arbres et toits n’en portent pas.</p>}
    </Part>
  )
}
