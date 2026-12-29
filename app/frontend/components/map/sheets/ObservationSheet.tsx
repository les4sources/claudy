import { plural } from '../../../utils/plural'
import { Button, DateField, Facts, Notice, SearchableSelect, TextArea, TextField } from '../../ui'
import { RealmIcon } from '../RealmIcon'
import { railsKeys } from './api'
import { useGesture, useSheet, useValues } from './context'
import { Audit, PhotoPicker, Photos, Remove, SaveButton, search, SheetForm, SheetFrame, Suggest, usePhotos, type Suggestion } from './parts'
import type { ObservationProps } from './types'

type Species = Suggestion & { common: string; latin: string | null; realm: string | null }

// Un relevé de biodiversité. Rien n'existe avant « Enregistrer ».
export function ObservationSheet({ sheet }: { sheet: ObservationProps }) {
  const { view } = useSheet()
  const { values, set, field, reset } = useValues(sheet.values)
  const { errors, busy, run } = useGesture()
  const photos = usePhotos()
  const { imported } = sheet

  async function save() {
    const answer = await run(sheet.url, sheet.id ? 'patch' : 'post', async () => {
      const { observerId, ...rest } = values
      return {
        ...(!sheet.id && sheet.point),
        // L'observateur d'un relevé importé n'a pas de compte Claudy : on n'y touche pas.
        observation: { ...railsKeys(imported ? rest : { ...rest, observerId }), photos: await photos.upload() },
      }
    })
    if (answer?.sheet?.kind !== 'observation') return
    reset(answer.sheet.values)
    photos.clear()
  }

  async function suggest(query: string) {
    const found = await search<Omit<Species, keyof Suggestion>>(sheet.suggestionsUrl, { q: query, realm: values.realm })
    return found.map((species) => ({ ...species, key: species.common, label: species.common, detail: species.latin }))
  }

  return (
    <SheetFrame over="Biodiversité" title={sheet.title}>
      <Photos
        photos={sheet.photos}
        canEdit={sheet.canEdit}
        remote={sheet.remotePhotos}
        credit={`Photos observations.be${imported?.observer ? ` © ${imported.observer}` : ''}`}
      />
      {imported && (
        <Notice title="Importé d’observations.be">
          {[imported.observer && `Observé par ${imported.observer}`, imported.photosCount > 0 && plural(imported.photosCount, 'photo')].filter(Boolean).join(', ')}
          {imported.url && (
            <>
              {' '}
              <a href={imported.url} target="_blank" rel="noopener">
                Voir la fiche d’origine
              </a>
            </>
          )}
          <br />
          Une nouvelle importation remplacera les changements faits ici.
        </Notice>
      )}
      <SheetForm
        canEdit={sheet.canEdit}
        errors={errors}
        onSubmit={() => void save()}
        footer={
          <>
            {!sheet.id && (
              <Button variant="ghost" onClick={() => view.act((map) => map.closePanel())}>
                Annuler
              </Button>
            )}
            <SaveButton busy={busy} photos={photos}>
              Enregistrer
            </SaveButton>
          </>
        }
      >
        <fieldset className="ui-field">
          <legend className="ui-label">Règne</legend>
          <div className="ui-ms-realms">
            {sheet.realms.map(({ value, label }) => (
              <label key={value}>
                <input type="radio" name="realm" className="ui-sr" required checked={values.realm === value} onChange={() => set('realm')(String(value))} />
                <RealmIcon realm={String(value)} label="" />
                {label}
              </label>
            ))}
          </div>
        </fieldset>
        <Suggest<Species>
          label="Espèce, nom commun"
          required
          maxLength={sheet.maxLength}
          placeholder="Ail des ours, chevreuil…"
          value={values.speciesCommon}
          onType={set('speciesCommon')}
          load={suggest}
          onPick={(species) => {
            set('speciesCommon')(species.common)
            if (!values.speciesLatin && species.latin) set('speciesLatin')(species.latin)
            if (!values.realm && species.realm) set('realm')(species.realm)
          }}
        />
        <TextField label="Nom latin" maxLength={sheet.maxLength} placeholder="Facultatif" {...field('speciesLatin')} />
        <div className="ui-ms-2">
          <DateField label="Date" required max={sheet.today} {...field('observedOn')} />
          <TextField label="Effectif" type="number" min={1} step={1} inputMode="numeric" placeholder="Facultatif" {...field('count')} />
        </div>
        {imported ? (
          <Facts items={[{ label: 'Observateur', value: imported.observer ?? 'Inconnu' }]} />
        ) : (
          <SearchableSelect label="Observateur" options={sheet.observers} value={values.observerId} onChange={set('observerId')} />
        )}
        <TextArea label="Notes" rows={3} placeholder="Stade, comportement, milieu…" {...field('description')} />
        {sheet.canEdit && <PhotoPicker photos={photos} accept={sheet.accept} maxSize={sheet.maxSize} />}
      </SheetForm>
      <Audit lines={sheet.audit} />
      {sheet.removeUrl && sheet.canEdit && <Remove label="Supprimer ce relevé" question="Supprimer ce relevé ?" url={sheet.removeUrl} />}
    </SheetFrame>
  )
}
