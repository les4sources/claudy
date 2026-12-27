import { useId, useState } from 'react'

import { Badge, Button, Confirm, DateField, Disclosure, SearchableSelect, TextArea, TextField } from '../../ui'
import { PlantThumb } from '../PlantThumb'
import { railsKeys } from './api'
import { useGesture, useSheet, useValues } from './context'
import { DatedNotes } from './DatedNotes'
import { Audit, Errors, PhotoPicker, Photos, Remove, SaveButton, search, SheetForm, SheetFrame, Suggest, usePhotos, type Suggestion } from './parts'
import { PlantHarvest } from './PlantHarvest'
import { PlantIdentify, type Botany } from './PlantIdentify'
import { Tasks } from './Tasks'
import type { PlantProps } from './types'

const HEALTH_TONE = { healthy: 'green', worrying: 'yellow', sick: 'red' } as const
const NO_BOTANY = { latinName: '', family: '' }

// Une plante du domaine : son dossier dans un seul formulaire, puis ce qui vit à
// côté (récolte, notes datées, tâches) et ce qui la pose sur la carte.
export function PlantSheet({ sheet }: { sheet: PlantProps }) {
  const { head, canEdit, choices } = sheet
  const { values, set, field, reset } = useValues(sheet.values)
  const [speciesId, setSpeciesId] = useState(sheet.speciesId)
  // Retenus par Pl@ntNet, pour une espèce que le catalogue n'a pas encore. Une
  // espèce retapée à la main n'est plus la sienne : ils partent avec.
  const [botany, setBotany] = useState(NO_BOTANY)
  const [identified, setIdentified] = useState<string[]>([])
  const { errors, busy, run } = useGesture()
  const photos = usePhotos()
  // Une nouvelle identification après chaque enregistrement.
  const [round, setRound] = useState(0)

  async function save() {
    const answer = await run(sheet.url, sheet.id ? 'patch' : 'post', async () => ({
      plant: {
        ...railsKeys({ ...values, speciesLatinName: botany.latinName, speciesFamily: botany.family }),
        photos: [...identified, ...(await photos.upload())],
      },
    }))
    if (answer?.sheet?.kind !== 'plant') return
    reset(answer.sheet.values)
    setSpeciesId(answer.sheet.speciesId)
    setBotany(NO_BOTANY)
    setIdentified([])
    setRound(round + 1)
    photos.clear()
  }

  // La variété appartient à l'espèce : en changer la vide.
  function chooseSpecies(species: Botany) {
    if (species.name !== values.speciesName) set('varietyName')('')
    set('speciesName')(species.name)
    setSpeciesId(species.speciesId)
    setBotany({ latinName: species.latinName, family: species.family ?? '' })
  }

  async function findSpecies(query: string) {
    const found = await search<{ id: number; name: string; latin_name: string | null }>(sheet.speciesUrl, { q: query })
    return found.map(({ id, name, latin_name }) => ({ key: String(id), label: name, detail: latin_name }))
  }

  async function findVarieties(query: string) {
    if (!speciesId) return []
    const found = await search<{ id: number; name: string }>(sheet.varietiesUrl.replace('__ID__', String(speciesId)), { q: query })
    return found.map(({ id, name }) => ({ key: String(id), label: name }))
  }

  const create = (text: string) => `Créer « ${text} »`
  const state = [head.status, head.healthLabel, values.production && `production ${labelOf(choices.productions, values.production).toLowerCase()}`]

  return (
    <SheetFrame
      over={head.number ? `Plante #${head.number.replace(/^#/, '')}` : 'Plante'}
      title={head.dead ? <s>{sheet.title}</s> : sheet.title}
      aside={
        sheet.id !== null && (
          <>
            {head.species && (
              <p className="ui-ms-species">
                {head.species}
                {head.latinName && <i>{head.latinName}</i>}
              </p>
            )}
            <p className="ui-ms-chips">
              <Badge>{head.status}</Badge>
              {!head.dead && <Badge tone={HEALTH_TONE[head.health as keyof typeof HEALTH_TONE] ?? 'neutral'}>{head.healthLabel}</Badge>}
              {head.stratumLabel && <Badge>{head.stratumLabel}</Badge>}
              {head.zone && <Badge>{head.zone}</Badge>}
            </p>
          </>
        )
      }
    >
      {sheet.photos.length > 0 ? (
        <Photos photos={sheet.photos} canEdit={canEdit} />
      ) : (
        sheet.id !== null && (
          <div className="ui-ms-noimg">
            <PlantThumb plant={{ thumbUrl: null, stratum: head.stratum, health: head.health, dead: head.dead }} />
          </div>
        )
      )}
      {sheet.placement && canEdit && <Placement key={String(sheet.placement.placed)} sheet={sheet} placement={sheet.placement} />}
      <SheetForm
        canEdit={canEdit}
        errors={errors}
        onSubmit={() => void save()}
        footer={
          <SaveButton busy={busy} photos={photos}>
            {sheet.id ? 'Enregistrer' : 'Créer la plante'}
          </SaveButton>
        }
      >
        <Disclosure summary="Identité" open>
          <div className="ui-ms-stack">
            {canEdit && (
              <PlantIdentify key={round} url={sheet.identifyUrl} onAttach={setIdentified} onAccept={chooseSpecies} />
            )}
            <Suggest
              label="Espèce"
              placeholder="Pommier, Néflier…"
              value={values.speciesName}
              onType={(text) => {
                set('speciesName')(text)
                setSpeciesId(null)
                setBotany(NO_BOTANY)
              }}
              onPick={(species: Suggestion) => chooseSpecies({ name: species.label, speciesId: Number(species.key), latinName: '', family: null })}
              load={findSpecies}
              createLabel={create}
              hint={speciesId ? undefined : values.speciesName ? 'Nouvelle espèce : créée à l’enregistrement.' : 'Une espèce absente de la liste se crée à l’enregistrement.'}
            />
            <Suggest label="Variété" placeholder="Reinette Hernaut" value={values.varietyName} onType={set('varietyName')} onPick={(variety: Suggestion) => set('varietyName')(variety.label)} load={findVarieties} createLabel={create} />
            <TextField label="Nom" placeholder="Pommier Reinette Hernaut cl" {...field('name')} />
            <div className="ui-ms-2">
              <TextField label="Numéro" inputMode="decimal" placeholder="42" {...field('number')} />
              <Known label="Zone" placeholder="Verger, Potager…" options={sheet.suggestions.zones} {...field('zone')} />
            </div>
          </div>
        </Disclosure>
        <Disclosure summary={sheet.id ? `État : ${state.filter(Boolean).join(', ').toLowerCase()}` : 'État'}>
          <div className="ui-ms-stack">
            <SearchableSelect label="Statut" options={choices.statuses} value={values.status} onChange={set('status')} />
            <SearchableSelect label="Santé" options={choices.healths} value={values.health} onChange={set('health')} placeholder="Inconnue" clearable />
            <SearchableSelect label="Production" options={choices.productions} value={values.production} onChange={set('production')} placeholder="Inconnue" clearable />
          </div>
        </Disclosure>
        <Disclosure summary="Origine">
          <div className="ui-ms-stack">
            <Known label="Pépinière" options={sheet.suggestions.nurseries} {...field('nursery')} />
            <SearchableSelect label="Type de plant" options={choices.stockTypes} value={values.stockType} onChange={set('stockType')} placeholder="Inconnu" clearable />
            <div className="ui-ms-2">
              <TextField label="Nombre de plants" type="number" min={1} {...field('plantCount')} />
              <TextField label="Prix d’achat (€)" inputMode="decimal" placeholder="24,50" {...field('purchasePrice')} />
            </div>
            <TextField label="Lien Notion" type="url" {...field('notionUrl')} />
          </div>
        </Disclosure>
        <Disclosure summary="Plantation">
          <div className="ui-ms-stack">
            <div className="ui-ms-2">
              <DateField label="Date" {...field('plantedOn')} />
              <TextField label="ou l’année seule" type="number" {...field('plantedYear')} />
            </div>
            <SearchableSelect label="Strate" options={choices.strata} value={values.stratum} onChange={set('stratum')} placeholder="Inconnue" clearable />
            <SearchableSelect label="Port" options={choices.habits} value={values.habit} onChange={set('habit')} placeholder="Inconnu" clearable />
            <SearchableSelect label="Peuplement" options={choices.populations} value={values.population} onChange={set('population')} placeholder="Inconnu" clearable />
            <TextField label="Altitude (m)" inputMode="decimal" {...field('altitude')} />
            <div className="ui-ms-2">
              <TextField label="Hauteur adulte (m)" inputMode="decimal" placeholder={sheet.mature.height} {...field('matureHeight')} />
              <TextField label="Envergure adulte (m)" inputMode="decimal" placeholder={sheet.mature.spread} {...field('matureSpread')} />
            </div>
            <p className="ui-hint">Vides, elles viennent de l’espèce et de la strate (trogne, cépée, palissé). Elles servent à dessiner la plante à maturité dans le relief 3D.</p>
          </div>
        </Disclosure>
        <TextArea label="Notes" rows={3} placeholder="Porte-greffe, pollinisateurs, historique…" {...field('notes')} />
        {canEdit && <PhotoPicker photos={photos} accept={sheet.accept} />}
      </SheetForm>
      {!sheet.id && <p className="ui-hint">Récolte, notes datées et tâches s’ajoutent une fois la plante créée.</p>}
      {sheet.harvest && <PlantHarvest harvest={sheet.harvest} canEdit={canEdit} />}
      {sheet.notes && <DatedNotes notes={sheet.notes} canEdit={canEdit} />}
      {sheet.tasks && <Tasks tasks={sheet.tasks} canEdit={canEdit} />}
      {sheet.values.notionUrl && (
        <p>
          <a href={sheet.values.notionUrl} target="_blank" rel="noopener">
            Ouvrir la fiche Notion
          </a>
        </p>
      )}
      <Audit lines={sheet.audit} />
      {sheet.id && canEdit && (
        <Remove label="Supprimer la plante" question={`Supprimer « ${sheet.title} » ?`} url={sheet.url}>
          Sa fiche, ses photos et son point disparaissent de la carte.
        </Remove>
      )}
    </SheetFrame>
  )
}

const labelOf = (options: PlantProps['choices']['statuses'], value: string) => options.find((option) => option.value === value)?.label ?? value

// Un champ libre qui propose ce que les autres plantes portent déjà.
function Known({ options, ...field }: { label: string; options: string[] } & Parameters<typeof TextField>[0]) {
  const id = useId()
  return (
    <div>
      <TextField list={id} autoComplete="off" {...field} />
      <datalist id={id}>
        {options.map((option) => (
          <option key={option} value={option} />
        ))}
      </datalist>
    </div>
  )
}

function Placement({ sheet, placement }: { sheet: PlantProps; placement: NonNullable<PlantProps['placement']> }) {
  const { view } = useSheet()
  const [asking, setAsking] = useState(false)
  const { errors, busy, run } = useGesture()
  if (!sheet.id || (!placement.placed && placement.dead)) return null
  const plant = { plantId: sheet.id, plantName: sheet.title, featureId: placement.featureId }
  return (
    <div>
      <div className="ui-ms-acts">
        {placement.placed ? (
          <Button small onClick={() => view.act((map) => map.movePlant(plant))}>
            Déplacer
          </Button>
        ) : (
          <Button small variant="primary" onClick={() => view.act((map) => map.placePlantFromPanel(plant))}>
            Placer sur la carte
          </Button>
        )}
        <Button small onClick={() => view.act((map) => map.gpsPlacePlant(plant))}>
          {placement.placed ? 'Placer ici (GPS)' : 'Je suis devant'}
        </Button>
        {placement.unplaceUrl && (
          <Button small variant="ghost" onClick={() => setAsking(true)}>
            Retirer de la carte
          </Button>
        )}
      </div>
      <Errors errors={errors} />
      <Confirm
        open={asking}
        title={`Retirer « ${sheet.title} » de la carte ?`}
        confirmLabel="Retirer"
        busy={busy}
        onCancel={() => setAsking(false)}
        onConfirm={() => placement.unplaceUrl && void run(placement.unplaceUrl, 'post').then(() => setAsking(false))}
      >
        Elle retournera dans la liste « à placer ».
      </Confirm>
    </div>
  )
}
