import { useState } from 'react'

import { DESIGN_COLORS, type Design, type DesignOption, type DesignType } from '../../../utils/map_relief_engine'
import { formatNumber, formatVolume } from '../../../utils/map_relief_format'
import { Confirm, IconButton } from '../../ui'
import { Choice, Part, type Option } from './controls'
import type { ReliefView } from './useReliefEngine'

const LABELS: Record<DesignType, string> = { swale: 'Baissière', keyline: 'Keyline', pond: 'Mare', hedge: 'Haie' }
const TOOLS = (Object.keys(LABELS) as DesignType[]).map((type) => ({ value: type, label: LABELS[type] }))

type Dimension = { key: DesignOption; label: string; options: Option<number>[] }
const meters = (...values: number[]) => values.map((value) => ({ value, label: value === 0 ? 'Aucune' : `${formatNumber(value, value % 1 ? 1 : 0)} m` }))

const TRENCH: Dimension[] = [
  { key: 'width', label: 'Largeur', options: meters(1, 2, 3) },
  { key: 'depth', label: 'Profondeur', options: meters(0.3, 0.5, 0.8) },
  { key: 'berm', label: 'Butte côté aval', options: meters(0, 0.4, 0.8) },
]
const DIMENSIONS: Record<DesignType, Dimension[]> = {
  swale: TRENCH,
  keyline: [...TRENCH, { key: 'grade', label: 'Pente', options: [0.5, 1, 2].map((value) => ({ value, label: `${formatNumber(value, value % 1 ? 1 : 0)} %` })) }],
  pond: [
    { key: 'radius', label: 'Rayon', options: meters(3, 5, 8, 12) },
    { key: 'pondDepth', label: 'Profondeur au centre', options: meters(0.8, 1.5, 2) },
  ],
  hedge: [
    { key: 'hedgeWidth', label: 'Largeur plantée', options: meters(3, 5, 8) },
    { key: 'hedgeBerm', label: 'Butte de terre et de litière', options: meters(0, 0.2, 0.4) },
  ],
}

// Les aménagements à l'essai : tracés sur le terrain, enregistrés (couche
// « Aménagements à l'essai » de la carte) et creusés dans le relief simulé. La
// pluie les compare au terrain actuel.
export function Designs({ state, act, canEdit }: ReliefView & { canEdit: boolean }) {
  const { tool, designs, settings } = state
  const [removing, setRemoving] = useState<Design | null>(null)
  return (
    <Part title="Aménagements à l’essai">
      {canEdit && <Choice label="En poser un" columns={2} options={TOOLS} value={tool} onChoose={(type) => act((relief) => relief.chooseTool(type))} />}
      {state.designHint && (
        <p className="ui-rl-say" role="status">
          {state.designHint}
        </p>
      )}
      {tool &&
        DIMENSIONS[tool].map(({ key, ...dimension }) => (
          <Choice key={key} {...dimension} value={settings[key]} onChoose={(value) => act((relief) => relief.setDesignOption(key, value))} />
        ))}
      {tool === 'hedge' && <p className="ui-hint">Sous une haie établie, le sol boit comme sous des arbres : environ 50 mm/h, avec une réserve de 80 mm.</p>}
      {designs.length === 0 ? (
        <p className="ui-hint">Aucun aménagement pour l’instant. Une keyline qui finit au bord d’une mare la remplit.</p>
      ) : (
        <ul className="ui-rl-designs">
          {designs.map((design) => (
            <li
              key={design.id}
              className={design.enabled ? undefined : 'is-off'}
              onMouseEnter={() => act((relief) => relief.highlightDesign(design.id))}
              onMouseLeave={() => act((relief) => relief.clearHighlight())}
            >
              {canEdit ? (
                <input
                  type="checkbox"
                  className="ui-map-check"
                  aria-label={`Compter ${nameOf(design)}`}
                  title={design.enabled ? 'Masquer sans supprimer' : 'Réafficher'}
                  checked={design.enabled}
                  onChange={() => act((relief) => void relief.toggleDesign(design.id))}
                />
              ) : null}
              <i className="ui-map-dot" style={{ background: DESIGN_COLORS[design.type] }} />
              <span>
                {nameOf(design)}
                <small>{`${sizeOf(design)} · ${effectOf(design)}`}</small>
                {design.water !== null && design.type !== 'hedge' && <small>{`${formatVolume(design.water)} d’eau en ce moment`}</small>}
              </span>
              {canEdit && <IconButton small icon="trash" label={`Supprimer ${nameOf(design)}`} onClick={() => setRemoving(design)} />}
            </li>
          ))}
        </ul>
      )}
      <Confirm
        open={removing !== null}
        title={`Supprimer « ${removing ? nameOf(removing) : ''} » ?`}
        confirmLabel="Supprimer"
        danger
        onConfirm={() => {
          if (removing) act((relief) => void relief.removeDesign(removing.id))
          setRemoving(null)
        }}
        onCancel={() => setRemoving(null)}
      >
        Pour comparer avec et sans, décoche-le plutôt : il reste dans la liste.
      </Confirm>
    </Part>
  )
}

const nameOf = (design: Design) => design.name || LABELS[design.type]

function sizeOf({ type, length, width, depth, grade, radius }: Design) {
  if (type === 'pond') return `rayon ${formatNumber(radius ?? 0)} m, ${formatNumber(depth ?? 0, 1)} m de fond`
  if (type === 'hedge') return `${formatNumber(length)} m × ${formatNumber(width ?? 5)} m`
  return `${formatNumber(length)} m${grade ? `, pente ${formatNumber(grade, 1)} %` : ''}`
}

function effectOf({ type, capacity }: Design) {
  if (type === 'keyline') return 'mène l’eau'
  if (type === 'hedge') return 'boit environ 50 mm/h'
  return `retient jusqu’à ${formatVolume(capacity)}`
}
