import { useState } from 'react'

import { Badge, Disclosure, Facts, MultiChoiceField, Notice, RichTextEditor, RichTextView, SearchableSelect, Status, TextArea, TextField } from '../../ui'
import { railsKeys } from './api'
import { useGesture, useSheet, useValues } from './context'
import { Audit, PhotoPicker, Photos, Remove, SaveButton, SheetForm, SheetFrame, usePhotos } from './parts'
import { Tasks } from './Tasks'
import type { FeatureProps, Unifi } from './types'
import { VoiceNotes } from './VoiceNotes'

// Un objet dessiné sur la carte. Chaque couche a ses champs : un réseau a
// des notes mises en forme, l'accueil parle trois langues, un tracé de gîte dit lequel il montre.
export function FeatureSheet({ sheet }: { sheet: FeatureProps }) {
  const { layer, canEdit, choices, unifi } = sheet
  const { view } = useSheet()
  const { values, set, field, reset } = useValues(sheet.values)
  const [venueKeys, setVenueKeys] = useState(sheet.venueKeys)
  const { errors, busy, run } = useGesture()
  const photos = usePhotos()
  // L'éditeur ne lit son texte qu'au montage : on le remonte après l'enregistrement.
  const [edition, setEdition] = useState(0)

  const network = layer.network
  const welcome = layer.kind === 'welcome'
  const venues = layer.kind === 'venues'
  const node = network !== null && sheet.featureKind === 'node'
  const line = network !== null && sheet.featureKind === 'line'
  const tap = node && network === 'water' && values.nodeType === 'tap'
  const linkable = unifi !== null && unifi.reason === null

  // Seuls les champs montrés partent : le reste ne change pas.
  function names() {
    const shown = ['name', 'description']
    if (node) shown.push('nodeType')
    if (node && network === 'water') shown.push('waterSource')
    if (node && network === 'ethernet') shown.push('equipment')
    if (linkable) shown.push('unifiDeviceId')
    if (line) shown.push('gauge')
    if (welcome) shown.push('nameEn', 'nameNl', 'descriptionEn', 'descriptionNl')
    if (welcome && sheet.featureKind === 'zone') shown.push('access')
    if (welcome && sheet.featureKind === 'point') shown.push('icon')
    if (layer.kind === 'management') shown.push('managementNotes')
    return shown
  }

  async function save() {
    const answer = await run(sheet.url, sheet.id ? 'patch' : 'post', async () => ({
      map_feature: {
        ...railsKeys(Object.fromEntries(names().map((name) => [name, values[name]]))),
        ...(venues && { venue_keys: venueKeys }),
        ...(!sheet.id && { map_layer_id: layer.id, feature_kind: sheet.featureKind, geometry: JSON.stringify(view.state.pendingGeometry) }),
        photos: await photos.upload(),
      },
    }))
    if (answer?.sheet?.kind !== 'feature') return
    reset(answer.sheet.values)
    setEdition((now) => now + 1)
    setVenueKeys(answer.sheet.venueKeys)
    photos.clear()
  }

  return (
    <SheetFrame
      over={layer.label}
      color={layer.color}
      title={sheet.title}
      aside={
        sheet.missingTranslations.length > 0 && (
          <span title="Traduction manquante : le français s’affiche à la place">
            <Badge tone="yellow">{`${sheet.missingTranslations.join(' · ').toUpperCase()} à traduire`}</Badge>
          </span>
        )
      }
    >
      <Photos photos={sheet.photos} canEdit={canEdit} />
      <SheetForm canEdit={canEdit} errors={errors} onSubmit={() => void save()} footer={<SaveButton busy={busy} photos={photos}>Enregistrer</SaveButton>}>
        <TextField
          label={welcome ? 'Nom, en français' : 'Nom'}
          placeholder={venues ? 'Facultatif : le nom du gîte ou de la salle sinon' : 'Le verger du haut, l’accès aux gîtes…'}
          {...field('name')}
        />
        {node && (
          <>
            <SearchableSelect label="Type de nœud" options={choices.nodeTypes} value={values.nodeType} onChange={set('nodeType')} placeholder="Choisir" clearable />
            {tap && (
              <SearchableSelect
                label="Origine de l’eau"
                options={choices.waterSources}
                value={values.waterSource}
                onChange={set('waterSource')}
                placeholder="Choisir"
                clearable
                hint={choices.nonPotable.includes(values.waterSource) ? 'Eau non potable, signalée en rouge sur la carte.' : undefined}
              />
            )}
            {network === 'ethernet' && (
              <SearchableSelect
                label="Équipement"
                options={choices.equipments}
                value={values.equipment}
                onChange={set('equipment')}
                placeholder="Aucun"
                clearable
                hint={values.equipment === 'unifi' && !unifi ? 'Enregistre la fiche pour choisir l’équipement UniFi et voir son statut.' : undefined}
              />
            )}
            {unifi && values.equipment === 'unifi' && <UnifiFields unifi={unifi} value={values.unifiDeviceId} onChange={set('unifiDeviceId')} />}
          </>
        )}
        {line && <SearchableSelect label="Calibre" options={choices.gauges} value={values.gauge} onChange={set('gauge')} />}
        {line && sheet.length !== null && <Facts items={[{ label: 'Longueur', value: `${sheet.length} m` }]} />}
        {network ? (
          <RichNotes key={edition} html={values.description} canEdit={canEdit} onChange={set('description')} />
        ) : (
          <TextArea label={welcome ? 'Description, en français' : 'Description'} rows={3} {...field('description')} />
        )}
        {welcome && sheet.featureKind === 'zone' && <SearchableSelect label="Type de zone" options={choices.access} value={values.access} onChange={set('access')} />}
        {welcome && sheet.featureKind === 'point' && (
          <SearchableSelect label="Icône" options={choices.icons} value={values.icon} onChange={set('icon')} placeholder="Sans icône" clearable />
        )}
        {welcome && (
          <Disclosure summary="Traductions (EN, NL)" open={sheet.missingTranslations.length > 0}>
            <div className="ui-ms-stack">
              <TextField label="Nom, en anglais" placeholder={values.name} {...field('nameEn')} />
              <TextArea label="Description, en anglais" rows={2} {...field('descriptionEn')} />
              <TextField label="Nom, en néerlandais" placeholder={values.name} {...field('nameNl')} />
              <TextArea label="Description, en néerlandais" rows={2} {...field('descriptionNl')} />
            </div>
          </Disclosure>
        )}
        {venues && <VenueChoices groups={choices.venues} values={venueKeys} onChange={setVenueKeys} />}
        {layer.kind === 'management' && (
          <TextArea label="Consigne de gestion" rows={3} placeholder="Désherbage régulier. Apport de cailloux tous les 2 ans." {...field('managementNotes')} />
        )}
        {canEdit && <PhotoPicker photos={photos} accept={sheet.accept} maxSize={sheet.maxSize} />}
      </SheetForm>
      {sheet.tasks && <Tasks tasks={sheet.tasks} canEdit={canEdit} />}
      {sheet.voiceNotes && <VoiceNotes notes={sheet.voiceNotes} canEdit={canEdit} />}
      <Audit lines={sheet.audit} />
      {sheet.id && canEdit && <Remove label="Supprimer cet objet" question="Supprimer cet objet de la carte ?" url={sheet.url} />}
    </SheetFrame>
  )
}

// Les notes d'un réseau : où et comment couper, l'état, ce qu'il faut savoir. De
// la mise en forme, sans fichier : les photos et vidéos ont leur bouton.
function RichNotes({ html, canEdit, onChange }: { html: string; canEdit: boolean; onChange: (html: string) => void }) {
  if (!canEdit && !html) return null
  return (
    <div className="ui-field">
      <span className="ui-label">Notes</span>
      {canEdit ? <RichTextEditor label="Notes" initialHtml={html} onChange={onChange} placeholder="Où et comment couper, l’état, ce qu’il faut savoir…" rows="6rem" /> : <RichTextView html={html} />}
    </div>
  )
}

// Un tracé peut en montrer plusieurs, superposés (la Chevêche sous la Hulotte).
function VenueChoices({ groups, values, onChange }: { groups: FeatureProps['choices']['venues']; values: string[]; onChange: (values: string[]) => void }) {
  if (groups.length === 0) return <p className="ui-hint">Tous les gîtes et salles ont déjà leur tracé.</p>
  return (
    <div className="ui-ms-stack">
      <p className="ui-hint">Ce que ce tracé montre :</p>
      {groups.map((group) => (
        <MultiChoiceField key={group.name} label={group.name} options={group.options} values={values} onChange={onChange} />
      ))}
    </div>
  )
}

const UNIFI_STATUS = { online: 'ok', offline: 'no', unknown: 'off' } as const

function UnifiFields({ unifi, value, onChange }: { unifi: Unifi; value: string; onChange: (value: string) => void }) {
  if (unifi.reason) return <Notice tone="todo">{`Statut UniFi indisponible (${unifi.reason}).`}</Notice>
  const { device } = unifi
  return (
    <>
      <SearchableSelect label="Équipement UniFi" options={unifi.devices} value={value} onChange={onChange} placeholder="Aucun" clearable />
      {device && (
        <Facts
          items={[
            { label: 'Statut', value: <Status kind={UNIFI_STATUS[device.status]} label={device.statusLabel} /> },
            ...(device.model ? [{ label: 'Modèle', value: device.model }] : []),
            ...(device.ip ? [{ label: 'IP', value: device.ip }] : []),
            ...(device.seenAt ? [{ label: 'Dernière remontée', value: device.seenAt }] : []),
          ]}
        />
      )}
    </>
  )
}
