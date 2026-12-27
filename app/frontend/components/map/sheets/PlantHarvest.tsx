import { useState } from 'react'

import { Button, Confirm } from '../../ui'
import { HarvestEditor, HarvestGrid } from '../Harvest'
import { useGesture } from './context'
import { Errors, Part } from './parts'
import type { Harvest } from './types'

// Le calendrier de récolte : celui de l'espèce, tant que la plante n'a pas le
// sien (une variété précoce, une exposition au nord).
export function PlantHarvest({ harvest, canEdit }: { harvest: Harvest; canEdit: boolean }) {
  const [draft, setDraft] = useState<Harvest['windows'] | null>(null)
  const [asking, setAsking] = useState(false)
  const { errors, busy, run } = useGesture()
  const { windows, inherited, species } = harvest

  async function customize() {
    const answer = await run(harvest.customizeUrl, 'post')
    if (answer?.sheet?.kind === 'plant') setDraft(answer.sheet.harvest?.windows ?? [])
  }

  async function save() {
    const parts = Object.fromEntries((draft ?? []).map(({ part, months }) => [part, months]))
    if (await run(harvest.url, 'patch', { harvest: { parts } })) setDraft(null)
  }

  async function forget() {
    await run(harvest.url, 'delete')
    setAsking(false)
    setDraft(null)
  }

  return (
    <Part title="Récolte">
      {inherited && species && <p className="ui-hint">{`Calendrier de l’espèce ${species}.`}</p>}
      {windows.length === 0 && !draft && <p className="ui-hint">Aucun calendrier de récolte.</p>}
      {draft ? <HarvestEditor windows={draft} parts={harvest.parts} onChange={setDraft} /> : windows.length > 0 && <HarvestGrid windows={windows} parts={harvest.parts} />}
      <Errors errors={errors} />
      {canEdit && (
        <div className="ui-ms-acts">
          {draft ? (
            <>
              <Button small variant="primary" loading={busy} onClick={() => void save()}>
                Enregistrer le calendrier
              </Button>
              <Button small variant="ghost" onClick={() => setDraft(null)}>
                Annuler
              </Button>
            </>
          ) : inherited ? (
            <Button small icon="pencil" loading={busy} onClick={() => void customize()}>
              Personnaliser pour cette plante
            </Button>
          ) : (
            <>
              <Button small icon="pencil" onClick={() => setDraft(windows)}>
                {windows.length > 0 ? 'Modifier le calendrier' : 'Écrire un calendrier'}
              </Button>
              {windows.length > 0 && (
                <Button small variant="ghost" onClick={() => setAsking(true)}>
                  {species ? 'Revenir au calendrier de l’espèce' : 'Effacer le calendrier'}
                </Button>
              )}
            </>
          )}
        </div>
      )}
      <Confirm
        open={asking}
        title={species ? `Reprendre le calendrier de l’espèce ${species} ?` : 'Effacer le calendrier de récolte de cette plante ?'}
        confirmLabel={species ? 'Reprendre' : 'Effacer'}
        danger
        busy={busy}
        onCancel={() => setAsking(false)}
        onConfirm={() => void forget()}
      >
        {species ? 'Le calendrier propre à cette plante est oublié.' : undefined}
      </Confirm>
    </Part>
  )
}
