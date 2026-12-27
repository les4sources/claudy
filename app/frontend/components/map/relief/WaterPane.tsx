import type { RainOption, RainSource, SoilState } from '../../../utils/map_relief_engine'
import { formatDuration, formatNumber } from '../../../utils/map_relief_format'
import { Button, DateField } from '../../ui'
import { Choice, Part, Readings, type Option } from './controls'
import { Designs } from './Designs'
import type { ReliefView } from './useReliefEngine'

const SOURCES: Option<RainSource>[] = [
  { value: 'typical', label: 'Averse type' },
  { value: 'real', label: 'Pluie réelle' },
]
const INTENSITIES: Option<number>[] = [
  { value: 10, label: 'Pluie', detail: '10 mm/h' },
  { value: 30, label: 'Forte', detail: '30 mm/h' },
  { value: 60, label: 'Orage', detail: '60 mm/h' },
]
const DURATIONS: Option<number>[] = [
  { value: 15, label: '15 min' },
  { value: 30, label: '30 min' },
  { value: 60, label: '1 h' },
  { value: 120, label: '2 h' },
]
const SOILS: Option<SoilState>[] = [
  { value: 'dry', label: 'Sec' },
  { value: 'normal', label: 'Normal' },
  { value: 'wet', label: 'Détrempé' },
]
const INFILTRATIONS: Option<number>[] = [
  { value: 2, label: 'Tassé', detail: '2 mm/h' },
  { value: 10, label: 'Prairie', detail: '10 mm/h' },
  { value: 40, label: 'Forêt', detail: '40 mm/h' },
]
const SPEEDS: Option<number>[] = [
  { value: 1, label: 'Lente' },
  { value: 4, label: 'Normale' },
  { value: 16, label: 'Rapide' },
]
const SPANS: Option<number>[] = [
  { value: 1, label: '1 jour' },
  { value: 3, label: '3 jours' },
  { value: 7, label: '7 jours' },
]

// Les pluies des inondations de la Vesdre et de l'Ourthe.
const FLOODS = { realDate: '2021-07-13', realDays: 3 }

// La pluie et ce qu'on creuse pour la retenir. Le geste principal d'abord, avec
// ce qu'il donne ; les réglages dessous.
export function WaterPane({ canEdit, today, ...view }: ReliefView & { canEdit: boolean; today: string }) {
  const { state, act } = view
  const { settings, rain } = state
  const setRain = (key: RainOption) => (value: number) => act((relief) => relief.setRain(key, value))
  return (
    <>
      <Part>
        <div className="ui-map-gestures">
          <Button variant="primary" small disabled={state.loading !== null} onClick={() => act((relief) => relief.togglePlay())}>
            {rain.playing ? 'Pause' : rain.time > 0 ? 'Reprendre' : 'Faire pleuvoir'}
          </Button>
          {rain.time > 0 && (
            <Button small icon="undo" onClick={() => act((relief) => relief.resetRain())}>
              Recommencer
            </Button>
          )}
        </div>
        <div className="ui-rl-rain">
          <p>
            {rain.summary}
            {rain.time > 0 && <b>{formatDuration(rain.time)}</b>}
          </p>
          {settings.rainSource === 'real' && <RainChart {...rain.real} />}
          {rain.stats.length > 0 && <Readings rows={rain.stats} />}
          {rain.comparison && (
            <>
              <h4>Avec les aménagements, par rapport au terrain actuel</h4>
              <Readings rows={rain.comparison} />
              <p className="ui-hint">L’eau retenue continue de s’infiltrer après l’averse : laisse tourner pour voir l’effet sur le sol.</p>
            </>
          )}
        </div>
      </Part>

      <Part title="La pluie">
        <Choice label="Laquelle" options={SOURCES} value={settings.rainSource} onChoose={(source) => act((relief) => void relief.setRainSource(source))} />
        {settings.rainSource === 'typical' ? (
          <>
            <Choice label="Intensité" options={INTENSITIES} value={settings.intensity} onChoose={setRain('intensity')} />
            <Choice label="Durée de l’averse" options={DURATIONS} value={settings.duration} onChoose={setRain('duration')} />
          </>
        ) : (
          <>
            <DateField
              label="À partir du"
              value={settings.realDate}
              min="1990-01-01"
              max={today}
              onChange={(event) => event.target.value && act((relief) => void relief.setRealRain({ realDate: event.target.value }))}
            />
            <Choice label="Pendant" options={SPANS} value={settings.realDays} onChoose={(realDays) => act((relief) => void relief.setRealRain({ realDays }))} />
            {(settings.realDate !== FLOODS.realDate || settings.realDays !== FLOODS.realDays) && (
              <Button small variant="ghost" onClick={() => act((relief) => void relief.setRealRain(FLOODS))}>
                Les inondations de juillet 2021
              </Button>
            )}
            {rain.real.status && (
              <p className="ui-hint" role="status">
                {rain.real.status}
              </p>
            )}
            <p className="ui-hint">Réanalyse horaire (Open-Meteo, ERA5) : les intensités sont lissées, une vraie averse tombe plus fort sur de courts moments.</p>
          </>
        )}
        <Choice label="Le sol au départ" options={SOILS} value={settings.soilState} onChoose={(soil) => act((relief) => relief.setSoilState(soil))} />
        {state.hasLandcover ? (
          <p className="ui-hint">Le sol boit selon ce qui le couvre, jusqu’à ce que sa réserve soit pleine ; après, l’eau ruisselle.</p>
        ) : (
          <Choice label="Le sol boit" options={INFILTRATIONS} value={settings.infiltration} onChoose={setRain('infiltration')} />
        )}
        <Choice label="Vitesse" options={SPEEDS} value={settings.speed} onChoose={setRain('speed')} />
      </Part>

      {(canEdit || state.designs.length > 0) && <Designs {...view} canEdit={canEdit} />}
    </>
  )
}

// La pluie heure par heure, et où en est le temps simulé.
function RainChart({ series, cursor }: { series: number[]; cursor: number }) {
  if (series.length === 0) return null
  const max = Math.max(1, ...series)
  const step = 100 / series.length
  return (
    <svg
      className="ui-rl-bars"
      viewBox="0 0 100 40"
      preserveAspectRatio="none"
      role="img"
      aria-label={`Pluie heure par heure, au plus ${formatNumber(max, 1)} mm/h`}
    >
      {series.map((value, hour) => {
        const height = (value / max) * 40
        return <rect key={hour} x={hour * step} y={40 - height} width={Math.max(step * 0.85, 0.3)} height={height} />
      })}
      <line x1={cursor * step} x2={cursor * step} y1="0" y2="40" />
    </svg>
  )
}
