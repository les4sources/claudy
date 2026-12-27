// La fiche d'une ESPÈCE : sa récolte par défaut, sa botanique, ses variétés et
// ses plantes. Rendu par `PlantSpeciesController#show` (`Maps::SpeciesProps#sheet`).
import { Head, router } from '@inertiajs/react'
import { useState } from 'react'

import { HarvestEditor, HarvestGrid } from '../../components/map/Harvest'
import { PlantRows, type PlantRowItem } from '../../components/map/PlantRows'
import { SpeciesDialog, type SpeciesValues } from '../../components/map/SpeciesDialog'
import type { HarvestWindow } from '../../components/map/types'
import { Varieties, type Variety } from '../../components/map/Varieties'
import { ActionButton, Button, Card, Empty, Facts, FormActions, PageHeader, UnsavedGuard, type SelectOption } from '../../components/ui'
import { keep } from '../../utils/visits'

export type Props = {
  species: SpeciesValues
  choices: { exposure: string[]; edibleParts: string[] }
  parts: SelectOption[]
  windows: HarvestWindow[]
  following: number
  varieties: Variety[]
  plants: PlantRowItem[]
  alive: number
  toPlace: number
  canEdit: boolean
  urls: { index: string; update: string; harvest: string; varieties: string }
}

const plants = (count: number) => `${count} plante${count > 1 ? 's' : ''} vivante${count > 1 ? 's' : ''}`

export default function Show(props: Props) {
  const { species, choices, varieties, alive, toPlace, canEdit, urls } = props
  const [editing, setEditing] = useState(false)

  return (
    <>
      <Head title={species.name} />
      <PageHeader
        crumbs={[{ label: 'Espèces', href: urls.index }, { label: species.name }]}
        title={species.name}
        phrase={
          <>
            {species.latinName && <i>{species.latinName}. </i>}
            {plants(alive)}
            {toPlace > 0 && `, dont ${toPlace} à placer`}.
          </>
        }
        actions={
          canEdit && (
            <>
              {alive === 0 && (
                <ActionButton
                  variant="ghost"
                  icon="trash"
                  href={urls.update}
                  method="delete"
                  confirm={{ title: `Retirer « ${species.name} » du catalogue ?`, confirmLabel: 'Retirer', danger: true }}
                >
                  Supprimer
                </ActionButton>
              )}
              <Button icon="pencil" onClick={() => setEditing(true)}>
                Modifier la fiche
              </Button>
            </>
          )
        }
      />
      <div className="ui-stack">
        <Harvest {...props} />
        <div className="ui-mp-2">
          <Card title="Fiche botanique">
            <Facts
              items={[
                { label: 'Famille', value: species.family },
                { label: 'Rusticité', value: species.hardiness },
                { label: 'Hauteur', value: species.height },
                { label: 'Envergure', value: species.spread },
                { label: 'Exposition', value: species.exposure.join(', ') },
                { label: 'Parties comestibles', value: species.edibleParts.join(', ') },
                { label: 'Autres noms', value: species.commonNames && <span className="ui-prewrap">{species.commonNames}</span> },
                {
                  label: 'Wikipédia',
                  value: species.wikipediaUrl && (
                    <a href={species.wikipediaUrl} target="_blank" rel="noopener">
                      Lire la page
                    </a>
                  ),
                },
                { label: 'Notes', value: species.notes && <span className="ui-prewrap">{species.notes}</span> },
              ]}
            />
          </Card>
          <Card title="Variétés" badge={varieties.length || undefined}>
            <Varieties varieties={varieties} canEdit={canEdit} createUrl={urls.varieties} />
          </Card>
        </div>
        <Card title="Plantes" badge={props.plants.length || undefined} sub={canEdit && alive > 0 && 'Tant qu’une plante vivante en dépend, l’espèce reste au catalogue.'}>
          {props.plants.length === 0 ? <Empty>Aucune plante de cette espèce.</Empty> : <PlantRows plants={props.plants} />}
        </Card>
      </div>
      {canEdit && <SpeciesDialog open={editing} onClose={() => setEditing(false)} species={species} choices={choices} url={urls.update} />}
    </>
  )
}

function Harvest({ windows, parts, following, canEdit, urls }: Props) {
  const [draft, setDraft] = useState<HarvestWindow[] | null>(null)
  const [busy, setBusy] = useState(false)

  const save = () =>
    router.patch(
      urls.harvest,
      { harvest: { parts: Object.fromEntries((draft ?? []).map(({ part, months }) => [part, months])) } },
      { ...keep, onStart: () => setBusy(true), onFinish: () => setBusy(false), onSuccess: () => setDraft(null) },
    )

  return (
    <Card
      title="Récolte par défaut"
      sub={following > 0 ? `Suivie par ${following} plante${following > 1 ? 's' : ''} sans calendrier à elle${following > 1 ? 's' : ''}.` : 'Aucune plante ne la suit pour l’instant.'}
    >
      <UnsavedGuard dirty={draft !== null && JSON.stringify(draft) !== JSON.stringify(windows)} />
      {draft ? (
        <>
          <p className="ui-hint">Coche les mois de chaque partie. Une partie sans mois ne se récolte pas.</p>
          <HarvestEditor windows={draft} parts={parts} onChange={setDraft} />
          <FormActions>
            <Button variant="primary" loading={busy} onClick={save}>
              Enregistrer
            </Button>
            <Button variant="ghost" onClick={() => setDraft(null)}>
              Annuler
            </Button>
          </FormActions>
        </>
      ) : (
        <>
          {windows.length > 0 ? <HarvestGrid windows={windows} parts={parts} /> : <Empty>Aucun calendrier de récolte.</Empty>}
          {canEdit && (
            <FormActions>
              <Button small icon="pencil" onClick={() => setDraft(windows)}>
                Modifier le calendrier
              </Button>
            </FormActions>
          )}
        </>
      )}
    </Card>
  )
}
