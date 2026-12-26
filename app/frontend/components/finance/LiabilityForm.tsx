import { Link, useForm } from '@inertiajs/react'
import type { FormEvent } from 'react'

import { centsToInput, isUnreadable, toCents } from '../../utils/money'
import {
  Button,
  ChoiceField,
  DateField,
  FormActions,
  FormErrors,
  FormSection,
  MoneyField,
  SearchableSelect,
  TextArea,
  TextField,
  UnsavedGuard,
  type SelectOption,
} from '../ui'

const AMOUNTS = ['claimed', 'low', 'high', 'retained', 'paid'] as const
type Amount = (typeof AMOUNTS)[number]

export type LiabilityFormProps = {
  liability: {
    label: string
    kind: string
    legalEntityId: string
    thirdPartyId: string
    teamId: string
    generalAccountId: string
    expectedOn: string
    installments: string
    status: string
    notes: string
  } & Record<Amount, number | null>
  kinds: (SelectOption & { hint: string })[]
  statuses: SelectOption[]
  maxInstallments: number
  entities: SelectOption[]
  thirdParties: SelectOption[]
  teams: SelectOption[]
  accounts: SelectOption[]
  urls: { index: string; update: string | null }
}

const LABELS = {
  label: 'Libellé',
  kind: 'Nature',
  legalEntity: 'Structure qui doit',
  claimedCents: 'Montant réclamé',
  lowCents: 'Fourchette, au moins',
  highCents: 'Fourchette, au plus',
  retainedCents: 'Montant retenu',
  paidCents: 'Déjà payé',
  expectedOn: 'Date probable de paiement',
  installments: 'Nombre de mensualités',
  status: 'Statut',
  base: 'La dette',
}

// Une dette ou un litige sans facture. « Montant retenu » vide = le haut de la
// fourchette, sinon le réclamé (`LiabilitiesController#apply_prudent_default`).
export function LiabilityForm({ liability, kinds, statuses, maxInstallments, entities, thirdParties, teams, accounts, urls }: LiabilityFormProps) {
  const form = useForm({
    ...liability,
    claimed: centsToInput(liability.claimed),
    low: centsToInput(liability.low),
    high: centsToInput(liability.high),
    retained: centsToInput(liability.retained),
    paid: centsToInput(liability.paid),
  })
  const { data } = form
  const errors = form.errors as Record<string, string | undefined>
  const set = (change: Partial<typeof data>) => form.setData((before) => ({ ...before, ...change }))

  const submit = (event: FormEvent) => {
    event.preventDefault()
    if (AMOUNTS.some((name) => isUnreadable(data[name]))) return
    form.transform((all) => ({
      liability: {
        label: all.label,
        kind: all.kind,
        legal_entity_id: all.legalEntityId,
        third_party_id: all.thirdPartyId,
        team_id: all.teamId,
        general_account_id: all.generalAccountId,
        expected_on: all.expectedOn,
        installments: all.installments,
        status: all.status,
        notes: all.notes,
        ...Object.fromEntries(AMOUNTS.map((name) => [name, centsToInput(toCents(all[name]))])),
      },
    }))
    if (urls.update) form.patch(urls.update, { preserveScroll: true })
    else form.post(urls.index, { preserveScroll: true })
  }

  const money = (name: Amount, placeholder: string, hint?: string) => (
    <MoneyField
      label={LABELS[`${name}Cents`]}
      value={data[name]}
      error={errors[`${name}Cents`]}
      placeholder={placeholder}
      hint={hint}
      onChange={(event) => set({ [name]: event.target.value })}
    />
  )

  return (
    <>
      <UnsavedGuard dirty={form.isDirty && !form.processing} />
      <form className="ui-form" onSubmit={submit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        <FormSection title="La dette">
          <TextField
            label={LABELS.label}
            required
            value={data.label}
            error={errors.label}
            placeholder="Taxe communale d’hébergement 2021-2025"
            onChange={(event) => set({ label: event.target.value })}
          />
          <ChoiceField
            label={LABELS.kind}
            options={kinds}
            value={data.kind}
            error={errors.kind}
            hint={kinds.find((kind) => kind.value === data.kind)?.hint}
            onChange={(kind) => set({ kind })}
          />
          <ChoiceField
            label={LABELS.legalEntity}
            options={entities}
            value={data.legalEntityId}
            error={errors.legalEntity}
            onChange={(legalEntityId) => set({ legalEntityId })}
          />
          <div className="ui-form-row">
            <SearchableSelect
              label="Créancier"
              clearable
              options={thirdParties}
              value={data.thirdPartyId}
              placeholder="Chercher un tiers…"
              hint="La commune, l’administration, le fournisseur."
              onChange={(thirdPartyId) => set({ thirdPartyId })}
            />
            <SearchableSelect
              label="Pôle concerné"
              clearable
              options={teams}
              value={data.teamId}
              placeholder="Aucun"
              hint="Pour que le pôle sache ce qui pèse sur lui."
              onChange={(teamId) => set({ teamId })}
            />
          </div>
        </FormSection>
        <FormSection
          title="Les montants"
          hint="Le montant retenu est celui que la trésorerie retire. Laissé vide, c’est le haut de la fourchette, sinon le montant réclamé. Retenir moins se justifie en note."
        >
          {money('claimed', '12 000')}
          <div className="ui-form-row">
            {money('low', '6 000')}
            {money('high', '12 000')}
          </div>
          <div className="ui-form-row">
            {money('retained', 'Le haut de la fourchette')}
            {money('paid', '0')}
          </div>
        </FormSection>
        <FormSection
          title="Quand"
          hint="Sans date, la dette sort de la trésorerie aujourd’hui : ne pas savoir quand on paiera ne dispense pas de payer. Un étalement obtenu se note en mensualités, la première à la date probable."
        >
          <div className="ui-form-row">
            <DateField label={LABELS.expectedOn} value={data.expectedOn} error={errors.expectedOn} onChange={(event) => set({ expectedOn: event.target.value })} />
            <TextField
              label={LABELS.installments}
              type="number"
              min={1}
              max={maxInstallments}
              value={data.installments}
              error={errors.installments}
              onChange={(event) => set({ installments: event.target.value })}
            />
          </div>
          <ChoiceField
            label={LABELS.status}
            options={statuses}
            value={data.status}
            error={errors.status}
            hint="Soldée : payée ou remplacée par une facture encodée. Abandonnée : le créancier a renoncé."
            onChange={(status) => set({ status })}
          />
        </FormSection>
        <FormSection title="Pour la suite">
          <SearchableSelect
            label="Compte de charge"
            clearable
            options={accounts}
            value={data.generalAccountId}
            placeholder="Chercher un compte…"
            hint="Pour le comptable, qui passera la provision à la clôture."
            onChange={(generalAccountId) => set({ generalAccountId })}
          />
          <TextArea
            label="Notes"
            rows={3}
            value={data.notes}
            placeholder="Courrier du…, contestation envoyée le…, ce qu’on conteste et pourquoi"
            onChange={(event) => set({ notes: event.target.value })}
          />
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
