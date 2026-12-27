import type { NivaCamera, NivaKey } from '../../../utils/map_relief_engine'
import { Button } from '../../ui'
import { Choice, Part, Toggle, type Option } from './controls'
import type { ReliefView } from './useReliefEngine'

const CAMERAS: Option<NivaCamera>[] = [
  { value: 'chase', label: 'Poursuite', title: 'Touche C' },
  { value: 'orbit', label: 'Libre', title: 'Touche C' },
]

// La Niva : la voiture du domaine, posée sur le terrain et conduite aux flèches.
export function NivaPane({ state, act }: ReliefView) {
  const { niva } = state
  return (
    <Part>
      <p className="ui-hint">La voiture du domaine, à conduire sur le relief. La nuit, ses phares et sa rampe éclairent le terrain.</p>
      <div className="ui-map-gestures">
        <Button small variant={niva.active || niva.placing ? 'secondary' : 'primary'} disabled={state.loading !== null} onClick={() => act((relief) => relief.toggleNiva())}>
          {niva.active ? 'Ranger la Niva' : niva.placing ? 'Annuler' : 'Prendre la Niva'}
        </Button>
        {niva.active && !niva.placing && (
          <Button small onClick={() => act((relief) => relief.moveNiva())}>
            La poser ailleurs
          </Button>
        )}
      </div>
      {niva.placing && (
        <p className="ui-rl-say" role="status">
          Clique sur le terrain pour la poser (Échap pour annuler).
        </p>
      )}
      {niva.active && (
        <>
          <Toggle label="Phares" hint="Touche H" checked={niva.low} onChange={() => act((relief) => relief.toggleNivaLight('low'))} />
          <Toggle label="Rampe et LED" hint="Touche L" checked={niva.bar} onChange={() => act((relief) => relief.toggleNivaLight('bar'))} />
          <Toggle label="Conduire de nuit" hint="Touche N" checked={niva.night} onChange={(on) => act((relief) => relief.setNight(on))} />
          <Choice label="Caméra" options={CAMERAS} value={niva.camera} onChoose={(mode) => act((relief) => relief.setNivaCamera(mode))} />
        </>
      )}
    </Part>
  )
}

const PAD: { key: NivaKey; glyph: string; label: string }[] = [
  { key: 'up', glyph: '↑', label: 'Avancer' },
  { key: 'left', glyph: '←', label: 'Tourner à gauche' },
  { key: 'brake', glyph: '■', label: 'Freiner' },
  { key: 'right', glyph: '→', label: 'Tourner à droite' },
  { key: 'down', glyph: '↓', label: 'Reculer' },
]

// Le tableau de bord, et le pavé pour la conduire au doigt : on maintient une
// flèche, comme une touche.
export function NivaDash({ state, act }: ReliefView) {
  const { active, hud } = state.niva
  if (!active) return null
  const steer = (key: NivaKey, down: boolean) => act((relief) => relief.steerNiva(key, down))
  return (
    <>
      {hud && (
        <div className="ui-rl-hud">
          <p>
            <b>{hud.speed}</b> km/h
          </p>
          <p>{hud.info}</p>
          {hud.message && (
            <p className={hud.stuck ? 'is-stuck' : 'is-warn'} role="status">
              {hud.message}
            </p>
          )}
        </div>
      )}
      <div className="ui-rl-pad">
        {PAD.map(({ key, glyph, label }) => (
          <button
            key={key}
            type="button"
            data-key={key}
            aria-label={label}
            onPointerDown={(event) => {
              event.preventDefault()
              steer(key, true)
            }}
            onPointerUp={() => steer(key, false)}
            onPointerLeave={() => steer(key, false)}
            onPointerCancel={() => steer(key, false)}
            onContextMenu={(event) => event.preventDefault()}
          >
            {glyph}
          </button>
        ))}
      </div>
    </>
  )
}
