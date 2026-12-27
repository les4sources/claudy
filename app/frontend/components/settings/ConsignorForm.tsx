// Un artisan du dépôt-vente et son contrat (`Settings::ConsignorProps`).
import { CheckboxField, ChoiceField, DateField, FormSection, SearchableSelect, TextArea, TextField, type SelectOption } from '../ui'
import { RecordForm, type RecordShell } from './RecordForm'

export type ConsignorFormProps = RecordShell & {
  consignor: {
    name: string
    email: string
    humanId: string
    portalEnabled: boolean
    commissionPercent: string
    settlementMode: string
    iban: string
    startsOn: string
    endsOn: string
    active: boolean
    notes: string
  }
  humans: (SelectOption & { email: string })[]
  modes: SelectOption[]
}

const LABELS = {
  humanId: 'Membre de l’équipe',
  name: 'Nom',
  email: 'Email',
  commissionPercent: 'Commission des 4 Sources (%)',
  settlementMode: 'Mode de règlement',
  iban: 'IBAN',
  startsOn: 'Début du contrat',
  endsOn: 'Fin du contrat',
  notes: 'Notes',
}
const MODE_HINTS: Record<string, string> = {
  invoice: 'Il nous envoie sa facture, traitée comme un achat.',
  transfer: 'On lui vire son net, passé en achat de marchandises.',
  volunteering: 'On lui vire son net comme défraiement de volontaire, en 619105 sur la Fondation.',
}

export function ConsignorForm({ consignor, humans, modes, ...shell }: ConsignorFormProps) {
  return (
    <RecordForm
      {...shell}
      section="Dépôt-vente"
      title={shell.persisted ? consignor.name : 'Nouvel artisan en dépôt-vente'}
      initial={consignor}
      labels={LABELS}
      check={(data) => ({ name: data.name.trim() ? undefined : 'Écris son nom.' })}
      payload={(data) => ({
        consignor: {
          human_id: data.humanId,
          name: data.name,
          email: data.email,
          portal_enabled: data.portalEnabled,
          commission_percent: data.commissionPercent,
          settlement_mode: data.settlementMode,
          iban: data.iban,
          starts_on: data.startsOn,
          ends_on: data.endsOn,
          active: data.active,
          notes: data.notes,
        },
      })}
      submitLabel="Ajouter l’artisan"
    >
      {({ data, errors, set, bind }) => (
        <>
          <FormSection title="L’artisan">
            <SearchableSelect
              label={LABELS.humanId}
              options={humans}
              value={data.humanId}
              clearable
              placeholder="Aucun"
              hint="Facultatif : le choisir remplit son nom et son email."
              onChange={(humanId) => {
                const human = humans.find((candidate) => candidate.value === humanId)
                set(human ? { humanId, name: human.label, ...(human.email && { email: human.email }) } : { humanId })
              }}
            />
            <div className="ui-form-row">
              <TextField label={LABELS.name} autoComplete="off" {...bind('name')} />
              <TextField type="email" label={LABELS.email} autoComplete="off" {...bind('email')} />
            </div>
            <CheckboxField
              label="Accès à l’espace artisan"
              hint="Il se connecte sur /portail par un code envoyé à son email, qui devient obligatoire. Rien d’autre de Claudy ne lui est ouvert."
              checked={data.portalEnabled}
              onChange={(event) => set({ portalEnabled: event.target.checked })}
            />
          </FormSection>
          <FormSection title="Le contrat">
            <TextField type="number" min={0} max={100} label={LABELS.commissionPercent} {...bind('commissionPercent')} />
            <ChoiceField label={LABELS.settlementMode} options={modes} value={data.settlementMode} hint={MODE_HINTS[data.settlementMode]} error={errors.settlementMode} onChange={(settlementMode) => set({ settlementMode })} />
            {data.settlementMode !== 'invoice' && <TextField label={LABELS.iban} placeholder="BE68 5390 0754 7034" autoComplete="off" {...bind('iban')} />}
            <div className="ui-form-row">
              <DateField label={LABELS.startsOn} {...bind('startsOn')} />
              <DateField label={LABELS.endsOn} hint="Facultative." {...bind('endsOn')} />
            </div>
            <CheckboxField label="Contrat actif" checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
            <TextArea label={LABELS.notes} rows={3} {...bind('notes')} />
          </FormSection>
        </>
      )}
    </RecordForm>
  )
}
