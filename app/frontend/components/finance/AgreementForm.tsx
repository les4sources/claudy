import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import {
  Button,
  CheckboxField,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  FormSection,
  SearchableSelect,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

export type AgreementFormProps = {
  agreement: {
    lodgingId: string
    beneficiaryName: string
    beneficiaryEmail: string
    beneficiaryIban: string
    beneficiaryThirdPartyId: string
    sharePercent: string
    period: string
    startsOn: string
    endsOn: string
    active: boolean
  }
  choices: Record<'lodgings' | 'periods' | 'thirdParties', SelectOption[]>
  urls: { index: string; update: string | null }
}

const LABELS = {
  lodging: 'Hébergement',
  sharePercent: 'Part reversée (%)',
  period: 'Périodicité',
  beneficiaryName: 'Nom',
  beneficiaryEmail: 'Email',
  beneficiaryIban: 'IBAN',
  beneficiaryThirdParty: 'Tiers comptable',
  startsOn: 'Début',
  endsOn: 'Fin',
}

// Un accord de partage : quel hébergement, à qui, quelle part, à quel rythme.
export function AgreementForm({ agreement, choices, urls }: AgreementFormProps) {
  const form = useForm(agreement)
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => {
    form.setData((before) => ({ ...before, ...change }))
    form.clearErrors(...(Object.keys(change).flatMap((field) => [field, field.replace(/Id$/, '')]) as never[]))
  }

  const submit = (event: FormEvent) => {
    event.preventDefault()
    form.transform((all) => ({
      revenue_share_agreement: {
        lodging_id: all.lodgingId,
        beneficiary_name: all.beneficiaryName,
        beneficiary_email: all.beneficiaryEmail,
        beneficiary_iban: all.beneficiaryIban,
        beneficiary_third_party_id: all.beneficiaryThirdPartyId,
        share_percent: all.sharePercent,
        period: all.period,
        starts_on: all.startsOn,
        ends_on: all.endsOn,
        active: all.active,
      },
    }))
    if (urls.update) form.patch(urls.update, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="L’hébergement partagé" hint="La périodicité décide de la période que « Générer le relevé » propose. La changer ne touche aucun relevé déjà émis.">
          <div className="ui-form-row">
            <SearchableSelect label={LABELS.lodging} options={choices.lodgings} value={data.lodgingId} error={errors.lodging} placeholder="Choisir" onChange={(lodgingId) => set({ lodgingId })} />
            <TextField
              label={LABELS.sharePercent}
              required
              type="number"
              min={1}
              max={100}
              value={data.sharePercent}
              error={errors.sharePercent}
              onChange={(event) => set({ sharePercent: event.target.value })}
            />
          </div>
          <ChoiceField label={LABELS.period} options={choices.periods} value={data.period} error={errors.period} onChange={(period) => set({ period })} />
        </FormSection>
        <FormSection
          title="Le bénéficiaire"
          hint="Sans email, le relevé s’émet quand même et se partage par son lien. Le tiers comptable porte la dette au 440000 : laissé vide, il est créé à la première émission."
        >
          <TextField label={LABELS.beneficiaryName} required value={data.beneficiaryName} error={errors.beneficiaryName} autoComplete="off" onChange={(event) => set({ beneficiaryName: event.target.value })} />
          <div className="ui-form-row">
            <TextField label={LABELS.beneficiaryEmail} type="email" value={data.beneficiaryEmail} error={errors.beneficiaryEmail} autoComplete="off" onChange={(event) => set({ beneficiaryEmail: event.target.value })} />
            <TextField label={LABELS.beneficiaryIban} value={data.beneficiaryIban} error={errors.beneficiaryIban} placeholder="BE68 5390 0754 7034" autoComplete="off" onChange={(event) => set({ beneficiaryIban: event.target.value })} />
          </div>
          <SearchableSelect
            label={LABELS.beneficiaryThirdParty}
            clearable
            options={choices.thirdParties}
            value={data.beneficiaryThirdPartyId}
            error={errors.beneficiaryThirdParty}
            placeholder="Créé à la première émission"
            onChange={(beneficiaryThirdPartyId) => set({ beneficiaryThirdPartyId })}
          />
        </FormSection>
        <FormSection title="La durée de l’accord">
          <div className="ui-form-row">
            <DateField label={LABELS.startsOn} required value={data.startsOn} error={errors.startsOn} onChange={(event) => set({ startsOn: event.target.value })} />
            <DateField label={LABELS.endsOn} value={data.endsOn} error={errors.endsOn} hint="Vide : sans échéance." onChange={(event) => set({ endsOn: event.target.value })} />
          </div>
          <CheckboxField label="Actif" checked={data.active} onChange={(event) => set({ active: event.target.checked })} />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={form.processing}>
            Enregistrer
          </Button>
          <Link className="ui-btn ui-btn-g" href={urls.index}>
            Annuler
          </Link>
        </FormActions>
      </form>
    </>
  )
}
