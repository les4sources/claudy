import { Fragment, useState, type FormEvent } from 'react'

import type { Sketch, SketchTool } from '../../../utils/map_engine'
import { Button, Confirm, Dialog, Icon, IconButton } from '../../ui'
import { MapGlyph, type MapGlyphName } from './glyphs'
import type { MapView } from './types'

// Les notes manuscrites : des dessins à main levée, rangés par dossier. La case
// en montre un sur la carte ; son nom le prend en main pour y dessiner.
export function SketchList({ options, state, act }: MapView) {
  const { list, shown, activeId } = state.sketches
  const [editing, setEditing] = useState<Sketch | 'new' | null>(null)
  const folders = [...new Set(list.map((sketch) => sketch.folder).filter((folder) => folder !== null))]

  return (
    <section className="ui-map-part">
      <div className="ui-map-part-h">
        <h3 className="ui-map-part-t">Notes manuscrites</h3>
        {!options.readOnly && <IconButton small icon="plus" label="Nouveau dessin" onClick={() => setEditing('new')} />}
      </div>
      {list.length === 0 && <p className="ui-hint">Aucun dessin.</p>}
      <ul className="ui-map-list">
        {list.map((sketch, index) => (
          <Fragment key={sketch.id}>
            {sketch.folder && sketch.folder !== list[index - 1]?.folder && <li className="ui-map-folder">{sketch.folder}</li>}
            <li className="ui-map-row">
              <input
                type="checkbox"
                className="ui-map-check"
                aria-label={`Afficher ${sketch.name}`}
                checked={shown.includes(sketch.id)}
                onChange={(event) => act((map) => map.sketches.setVisible(sketch.id, event.target.checked))}
              />
              <button
                type="button"
                className="ui-map-pick"
                aria-pressed={activeId === sketch.id}
                disabled={options.readOnly}
                title={options.readOnly ? undefined : `Dessiner dans « ${sketch.name} »`}
                onClick={() => act((map) => map.sketches.toggleActive(sketch.id))}
              >
                <span className="ui-map-pick-t">{sketch.name}</span>
                <span className="ui-map-n">{sketch.count}</span>
              </button>
              {!options.readOnly && <IconButton small icon="dots" label={`Renommer, ranger ou supprimer ${sketch.name}`} onClick={() => setEditing(sketch)} />}
            </li>
          </Fragment>
        ))}
      </ul>
      {editing && <SketchForm sketch={editing === 'new' ? null : editing} folders={folders} act={act} onClose={() => setEditing(null)} />}
    </section>
  )
}

function SketchForm({ sketch, folders, act, onClose }: { sketch: Sketch | null; folders: string[]; act: MapView['act']; onClose: () => void }) {
  const [name, setName] = useState(sketch?.name ?? '')
  const [folder, setFolder] = useState(sketch?.folder ?? '')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const [removing, setRemoving] = useState(false)

  function submit(event: FormEvent) {
    event.preventDefault()
    setBusy(true)
    act((map) => {
      void map.sketches.saveForm(sketch?.id ?? null, { name, folder }).then((message) => {
        setBusy(false)
        if (message) setError(message)
        else onClose()
      })
    })
  }

  return (
    <Dialog
      open
      onClose={onClose}
      title={sketch ? sketch.name : 'Nouveau dessin'}
      footer={
        <>
          {sketch && (
            <Button variant="danger" onClick={() => setRemoving(true)}>
              Supprimer
            </Button>
          )}
          <Button variant="primary" type="submit" form="map-sketch-form" loading={busy}>
            Enregistrer
          </Button>
        </>
      }
    >
      <form id="map-sketch-form" className="ui-map-form" onSubmit={submit}>
        <div className="ui-field">
          <label className="ui-label" htmlFor="map-sketch-name">
            Nom
          </label>
          <input id="map-sketch-name" className="ui-input" required maxLength={120} autoFocus value={name} onChange={(event) => setName(event.target.value)} />
        </div>
        <div className="ui-field">
          <label className="ui-label" htmlFor="map-sketch-folder">
            Dossier (facultatif)
          </label>
          <input id="map-sketch-folder" className="ui-input" maxLength={120} list="map-sketch-folders" value={folder} onChange={(event) => setFolder(event.target.value)} />
          <datalist id="map-sketch-folders">
            {folders.map((known) => (
              <option key={known} value={known} />
            ))}
          </datalist>
        </div>
        {error && (
          <p className="ui-err" role="alert">
            {error}
          </p>
        )}
      </form>
      {sketch && (
        <Confirm
          open={removing}
          title={`Supprimer « ${sketch.name} » ?`}
          confirmLabel="Supprimer"
          danger
          onCancel={() => setRemoving(false)}
          onConfirm={() => {
            act((map) => void map.sketches.remove(sketch.id))
            onClose()
          }}
        >
          Ses traits disparaîtront de la carte.
        </Confirm>
      )}
    </Dialog>
  )
}

const TOOLS: { tool: SketchTool; label: string; glyph: MapGlyphName }[] = [
  { tool: 'pen', label: 'Stylo', glyph: 'pen' },
  { tool: 'eraser', label: 'Gomme : touche un trait pour l’effacer', glyph: 'eraser' },
  { tool: 'hand', label: 'Main : déplacer la carte', glyph: 'hand' },
]

// La barre de dessin : le stylo et la gomme figent la carte, la main la rend.
export function SketchBar({ state, act }: MapView) {
  const { list, activeId, tool, canUndo, status } = state.sketches
  const sketch = list.find((one) => one.id === activeId)
  if (!sketch) return null
  return (
    <div className="ui-map-bar" role="toolbar" aria-label="Outils des notes manuscrites">
      <b className="ui-map-bar-t">{sketch.name}</b>
      {TOOLS.map((one) => (
        <button
          key={one.tool}
          type="button"
          className="ui-map-tool"
          title={one.label}
          aria-label={one.label}
          aria-pressed={tool === one.tool}
          onClick={() => act((map) => map.sketches.setTool(one.tool))}
        >
          <MapGlyph name={one.glyph} />
        </button>
      ))}
      <button type="button" className="ui-map-tool" title="Annuler le dernier geste" aria-label="Annuler le dernier geste" disabled={!canUndo} onClick={() => act((map) => map.sketches.undo())}>
        <Icon name="undo" />
      </button>
      {status === 'error' ? (
        <Button small variant="danger" onClick={() => act((map) => map.sketches.save())}>
          Pas enregistré, réessayer
        </Button>
      ) : (
        <span className="ui-map-bar-s" aria-live="polite">
          {status === 'saving' ? 'Enregistrement…' : 'Enregistré'}
        </span>
      )}
      <Button small variant="primary" onClick={() => act((map) => map.sketches.deactivate())}>
        Terminer
      </Button>
    </div>
  )
}
