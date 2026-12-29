// Paramètres › Cuisine : ce que Claudy propose en composant un séjour. Rendu par
// `Kitchen::SettingsController#show` (`Settings::KitchenProps`).
import { Head } from '@inertiajs/react'

import { KitchenTabs } from '../../../components/settings/KitchenTabs'
import { useRecordForm } from '../../../components/settings/useRecordForm'
import { centsToInput, toCents } from '../../../utils/money'
import { Button, CheckboxField, FormActions, FormSection, MoneyField, MultiChoiceField, PageHeader, SearchableSelect, TextField, UnsavedGuard, type SelectOption } from '../../../components/ui'

type Family = { key: string; label: string; hint: string; enabled: boolean; defaultHumanId: string; maxPeople: string; leadDays: string }

export type Props = {
  families: Family[]
  people: SelectOption[]
  coordinatorEmail: string
  publicFoodOffer: boolean
  accounts: SelectOption[]
  expenseAccountIds: string[]
  cook: { percent: string; vatPercent: string; consumables: { kind: string; label: string; cents: number }[] }
  urls: { submit: string; products: string }
}

const flag = (checked: boolean) => (checked ? '1' : '0')

export default function Show({ families, people, coordinatorEmail, publicFoodOffer, accounts, expenseAccountIds, cook, urls }: Props) {
  const { data, set, bind, errors, onSubmit, dirty, processing } = useRecordForm({
    initial: { families, coordinatorEmail, publicFoodOffer, expenseAccountIds, cookPercent: cook.percent, cookVatPercent: cook.vatPercent, consumables: Object.fromEntries(cook.consumables.map(({ kind, cents }) => [kind, centsToInput(cents)])) as Record<string, string> },
    payload: (values) => ({
      kitchen: {
        ...Object.fromEntries(
          values.families.map((family) => [
            family.key,
            { enabled: flag(family.enabled), default_human_id: family.defaultHumanId, max_people: family.maxPeople, lead_days: family.leadDays },
          ]),
        ),
        coordinator_email: values.coordinatorEmail,
        public_food_offer: flag(values.publicFoodOffer),
        expense_account_ids: values.expenseAccountIds,
        cook: {
          percent: values.cookPercent,
          vat_percent: values.cookVatPercent,
          consumables: Object.fromEntries(Object.entries(values.consumables).map(([kind, amount]) => [kind, centsToInput(toCents(amount)) || amount])),
        },
      },
    }),
    method: 'patch',
    url: urls.submit,
  })
  const change = (key: string, values: Partial<Family>) => set({ families: data.families.map((family) => (family.key === key ? { ...family, ...values } : family)) })

  return (
    <>
      <Head title="Cuisine" />
      <PageHeader title="Cuisine" phrase="Ce que Claudy propose en composant un séjour. Les plafonds et les délais avertissent, ils ne bloquent jamais." />
      <KitchenTabs current="settings" settings={urls.submit} products={urls.products} />
      <UnsavedGuard dirty={dirty} />
      <form className="ui-form" onSubmit={onSubmit} noValidate>
        {data.families.map((family) => (
          <FormSection key={family.key} title={family.label} hint={family.hint}>
            <CheckboxField label="Proposée" hint="Décochée, elle ne se choisit plus ; les demandes déjà prises restent." checked={family.enabled} onChange={(event) => change(family.key, { enabled: event.target.checked })} />
            {family.enabled && (
              <>
                <SearchableSelect label="S’en charge par défaut" options={people} value={family.defaultHumanId} clearable placeholder="Personne" onChange={(defaultHumanId) => change(family.key, { defaultHumanId })} />
                <div className="ui-form-row">
                  <TextField type="number" min={1} label="Plafond de convives" placeholder="Aucun" hint="Au-delà, un avertissement à la saisie." value={family.maxPeople} onChange={(event) => change(family.key, { maxPeople: event.target.value })} />
                  <TextField type="number" min={0} label="Délai minimum, en jours" placeholder="Aucun" hint="En deçà, un avertissement à la saisie." value={family.leadDays} onChange={(event) => change(family.key, { leadDays: event.target.value })} />
                </div>
              </>
            )}
          </FormSection>
        ))}
        <FormSection title="Ce qu’on doit à la cuisine" hint="Pour chaque service passé : le prix payé par le client, moins les consommables, fois la part. Le reste est la marge des 4 Sources. Les relevés déjà émis ne bougent pas.">
          <div className="ui-form-row">
            <TextField type="number" min={0} max={100} label="Part de qui cuisine, en %" {...bind('cookPercent')} />
            <TextField type="number" min={0} max={100} label="TVA sur les repas, en %" hint="Ajoutée seulement quand une société est payée à sa place." {...bind('cookVatPercent')} />
          </div>
          <div className="ui-form-row">
            {cook.consumables.map(({ kind, label }) => (
              <MoneyField
                key={kind}
                label={`Consommables, ${label.toLowerCase()}`}
                hint="Par personne."
                value={data.consumables[kind]}
                error={(errors as Record<string, string | undefined>)[`consumables${kind.replace(/(?:^|_)(\w)/g, (_, letter: string) => letter.toUpperCase())}`]}
                onChange={(event) => set({ consumables: { ...data.consumables, [kind]: event.target.value } })}
              />
            ))}
          </div>
        </FormSection>
        <FormSection title="Au grand public">
          <CheckboxField
            label="Montrer les repas, le pain et l’épicerie au grand public"
            hint="Dans le formulaire de réservation en ligne et l’email de confirmation. Décoché, rien n’en parle ; les pages séjour des clients ne changent pas."
            checked={data.publicFoodOffer}
            onChange={(event) => set({ publicFoodOffer: event.target.checked })}
          />
        </FormSection>
        <FormSection title="Coordination">
          <TextField type="email" label="Email de coordination" hint="Prévenu quand la cuisine refuse une demande ou se désiste." {...bind('coordinatorEmail')} />
        </FormSection>
        <FormSection title="Comptes de charge" hint="Où la compta range les dépenses de la cuisine. C’est ce que lit le bilan de la cuisine.">
          {accounts.length > 0 ? (
            <MultiChoiceField label="Comptes de charge de la cuisine" options={accounts} values={data.expenseAccountIds} onChange={(ids) => set({ expenseAccountIds: ids })} />
          ) : (
            <p>
              Aucun compte de charge actif au plan comptable. Lance <code>rake finance:seed_kitchen_accounts</code> pour poser ceux de la cuisine.
            </p>
          )}
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={processing}>
            Enregistrer
          </Button>
        </FormActions>
      </form>
    </>
  )
}
