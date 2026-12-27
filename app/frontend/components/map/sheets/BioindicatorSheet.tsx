import { Button, DateField, Disclosure, Facts, TextArea } from '../../ui'
import { AgronomyIcon } from '../AgronomyIcon'
import { railsKeys } from './api'
import { useGesture, useSheet, useValues } from './context'
import { Audit, Errors, Part, PhotoPicker, Photos, Prose, Remove, SaveButton, SheetForm, SheetFrame, usePhotos } from './parts'
import type { BioindicatorProps } from './types'

// Un relevé de plantes bio-indicatrices : des photos, puis ce que Claude y lit
// du sol (l'analyse arrive par l'API, elle ne se modifie pas ici).
export function BioindicatorSheet({ sheet }: { sheet: BioindicatorProps }) {
  const { view } = useSheet()
  const { field, values, reset } = useValues(sheet.values)
  const { errors, busy, run } = useGesture()
  const photos = usePhotos()

  async function save() {
    const answer = await run(sheet.url, sheet.id ? 'patch' : 'post', async () => ({
      ...(!sheet.id && sheet.point),
      bioindicator: { ...railsKeys(values), photos: await photos.upload() },
    }))
    if (answer?.sheet?.kind !== 'bioindicator') return
    reset(answer.sheet.values)
    photos.clear()
  }

  return (
    <SheetFrame over="Plantes bio-indicatrices" title={sheet.title}>
      <Photos photos={sheet.photos} canEdit={sheet.canEdit} />
      {sheet.status && <SoilStatus status={sheet.status} canEdit={sheet.canEdit} />}
      {sheet.analysis && <Analysis analysis={sheet.analysis} />}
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
        {sheet.canEdit && (
          <PhotoPicker
            photos={photos}
            accept={sheet.accept}
            label={sheet.id ? undefined : 'Photographier les plantes'}
            hint={sheet.id ? undefined : 'Une vue d’ensemble et des gros plans (feuilles, fleurs) aident l’identification.'}
          />
        )}
        <DateField label="Date" required max={sheet.today} {...field('observedOn')} />
        <TextArea label="Notes" rows={3} placeholder="Sol piétiné, bas de pente, après la pluie…" {...field('description')} />
      </SheetForm>
      <Audit lines={sheet.audit} />
      {sheet.removeUrl && sheet.canEdit && <Remove label="Supprimer ce relevé" question="Supprimer ce relevé ?" url={sheet.removeUrl} />}
    </SheetFrame>
  )
}

function SoilStatus({ status, canEdit }: { status: NonNullable<BioindicatorProps['status']>; canEdit: boolean }) {
  const { errors, busy, run } = useGesture()
  return (
    <>
      <div className="ui-ms-soil">
        <AgronomyIcon agronomy={status.pending ? null : status.agronomy} size={26} />
        <div>
          <b>{status.label}</b>
          {status.detail && <small>{status.detail}</small>}
        </div>
        {status.requestUrl && canEdit && (
          <Button small loading={busy} title="Le relevé repasse « À analyser » (nouvelles photos, doute…)" onClick={() => void run(status.requestUrl!, 'post')}>
            Redemander
          </Button>
        )}
      </div>
      <Errors errors={errors} />
    </>
  )
}

function Analysis({ analysis }: { analysis: NonNullable<BioindicatorProps['analysis']> }) {
  return (
    <>
      <Part title="Diagnostic du sol">
        <Prose text={analysis.summary} />
        {analysis.indicators.length > 0 && (
          <ul className="ui-ms-signs">
            {analysis.indicators.map((indicator) => (
              <li key={indicator.key} title={`Signe ${indicator.strengthLabel}`}>
                {indicator.label}
                <span aria-hidden="true">{'●'.repeat(indicator.strength) + '○'.repeat(3 - indicator.strength)}</span>
                <span className="ui-sr">, signe {indicator.strengthLabel}</span>
              </li>
            ))}
          </ul>
        )}
        {analysis.advice && (
          <div className="ui-ms-advice">
            <b>Pistes</b>
            <Prose text={analysis.advice} />
          </div>
        )}
      </Part>
      <Part title="Espèces vues" count={analysis.species.length}>
        <ul className="ui-ms-list">
          {analysis.species.map((species) => (
            <li key={species.name}>
              <div className="ui-ms-line">
                <AgronomyIcon agronomy={species.agronomy} />
                <div>
                  <b>{species.name}</b>
                  <small>
                    {species.latinName && <i>{species.latinName}</i>}
                    {species.latinName && species.detail && ' · '}
                    {species.detail}
                  </small>
                </div>
              </div>
              {species.note && <Prose text={species.note} />}
              {species.facts.length > 0 && (
                <Disclosure summary="Ce qu’elle dit du sol">
                  <Facts items={species.facts} />
                </Disclosure>
              )}
            </li>
          ))}
        </ul>
        <p className="ui-hint">{analysis.caution}</p>
      </Part>
    </>
  )
}
