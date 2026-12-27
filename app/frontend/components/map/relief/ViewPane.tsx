import type { Base, Overlay, PlantFilter, PlantMode } from '../../../utils/map_relief_engine'
import { formatNumber } from '../../../utils/map_relief_format'
import { Button } from '../../ui'
import { Choice, Part, Slider, Toggle, type Option } from './controls'
import type { ReliefView } from './useReliefEngine'

type BaseOption = Option<Base> & { needs?: 'hasSurface' | 'hasLandcover'; legend?: string }

// Trois fonds pour voir, puis ceux de la « station », pour placer les espèces.
const BASES: BaseOption[] = [
  { value: 'ortho', label: 'Ortho 2026' },
  { value: 'altitudes', label: 'Altitudes' },
  {
    value: 'canopy',
    label: 'Végétation',
    needs: 'hasSurface',
    legend: 'Hauteur au-dessus du sol : beige pour l’herbe, vert clair pour les arbustes, vert sombre pour les grands arbres.',
  },
  {
    value: 'aspect',
    label: 'Exposition',
    legend: 'Orangé : pentes tournées vers le sud, chaudes. Bleu : vers le nord, fraîches. Gris : à plat.',
  },
  {
    value: 'wetness',
    label: 'Humidité',
    legend: 'Indice : où le relief rassemble l’eau. Beige sec, vert frais, bleu humide.',
  },
  {
    value: 'frost',
    label: 'Gel',
    legend: 'Indice : la nuit, l’air froid coule comme l’eau et stagne dans les fonds. Plus c’est violet, plus le risque de gelée est fort.',
  },
  {
    value: 'landcover',
    label: 'Occupation',
    needs: 'hasLandcover',
    legend: 'Occupation du sol 2023 (SPW, WalOUS) : feuillus, résineux, prairie, revêtement, bâti, eau. Elle dit combien la pluie s’infiltre.',
  },
  { value: 'blocks', label: 'Blocs', legend: 'Le domaine en cubes de 2 m, arbres et bâtiments compris.' },
]

const CONTOURS: Option<number>[] = [
  { value: 0, label: 'Aucune' },
  { value: 1, label: '1 m' },
  { value: 2.5, label: '2,5 m' },
  { value: 5, label: '5 m' },
]

const OVERLAYS: { key: Overlay; label: string; hint: string }[] = [
  { key: 'axes', label: 'Axes d’écoulement', hint: 'Où l’eau se rassemble, du bleu clair au bleu profond' },
  { key: 'hollows', label: 'Cuvettes', hint: 'Les creux où l’eau stagne avant de déborder' },
  { key: 'features', label: 'Objets de la carte', hint: 'Lieux, gestion, accueil et réseaux' },
  { key: 'particles', label: 'Traceurs du courant', hint: 'Des points suivent l’eau pendant la pluie' },
]

const PLANT_MODES: Option<PlantMode>[] = [
  { value: 'off', label: 'Masquées' },
  { value: 'markers', label: 'Repères' },
  { value: 'mature', label: 'À maturité' },
]
const PLANT_FILTERS: Option<PlantFilter>[] = [
  { value: 'all', label: 'Toutes' },
  { value: 'planned', label: 'En projet' },
  { value: 'existing', label: 'En place' },
]

export function ViewPane({ state, act }: ReliefView) {
  const { settings, plants } = state
  const bases = BASES.filter(({ needs }) => !needs || state[needs])
  const legend = bases.find((base) => base.value === settings.base)?.legend
  return (
    <>
      <Part>
        <Choice label="Fond" columns={2} options={bases} value={settings.base} onChoose={(base) => act((relief) => void relief.setBase(base))} />
        {legend && <p className="ui-hint">{legend}</p>}
        <Choice
          label="Moment"
          options={[
            { value: 'day', label: 'Jour' },
            { value: 'night', label: 'Nuit' },
          ]}
          value={state.niva.night ? 'night' : 'day'}
          onChoose={(moment) => act((relief) => relief.setNight(moment === 'night'))}
        />
        <Slider
          label="Exagération du relief"
          reading={`×${formatNumber(settings.exaggeration, 1)}`}
          min={1}
          max={5}
          step={0.5}
          value={settings.exaggeration}
          onChange={(value) => act((relief) => relief.setExaggeration(value))}
        />
        <Choice label="Courbes de niveau" options={CONTOURS} value={settings.contour} onChoose={(interval) => act((relief) => relief.setContour(interval))} />
        <Button small variant="ghost" onClick={() => act((relief) => relief.resetView())}>
          Recentrer la vue
        </Button>
      </Part>
      <Part title="Sur le relief">
        {OVERLAYS.map(({ key, ...overlay }) => (
          <Toggle key={key} {...overlay} checked={settings[key]} onChange={(on) => act((relief) => relief.toggle(key, on))} />
        ))}
        {state.hasSurface && (
          <Toggle
            label="Arbres et toits en relief"
            hint="À leur vraie hauteur, même sur un relief exagéré"
            checked={settings.solidSurface}
            onChange={(on) => act((relief) => relief.toggleSurface(on))}
          />
        )}
      </Part>
      <Part title="Plantes nourricières">
        {plants.total === 0 ? (
          <p className="ui-hint">Aucune plante placée sur la carte.</p>
        ) : (
          <>
            <Choice label="Les montrer" options={PLANT_MODES} value={settings.plantMode} onChoose={(mode) => act((relief) => relief.setPlantMode(mode))} />
            {settings.plantMode !== 'off' && (
              <Choice label="Lesquelles" options={PLANT_FILTERS} value={settings.plantFilter} onChoose={(filter) => act((relief) => relief.setPlantFilter(filter))} />
            )}
            <p className="ui-hint">{`${plants.total} plante${plants.total > 1 ? 's' : ''} placée${plants.total > 1 ? 's' : ''}, dont ${plants.planned} en projet.`}</p>
          </>
        )}
      </Part>
    </>
  )
}
