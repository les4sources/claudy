// Les carnets de l'épicerie : le compte vers lequel pointent leurs QR, et le compte
// de produit de chacun. Rendu par `Shop::SettingsController#show`
// (`Settings::ShopProps`).
import { Head, Link } from '@inertiajs/react'

import { useRecordForm } from '../../../components/settings/useRecordForm'
import { Button, FormActions, FormErrors, FormSection, Notice, PageHeader, SearchableSelect, TextField, UnsavedGuard, type SelectOption } from '../../../components/ui'

export type Props = {
  settings: { beneficiaryName: string; iban: string; bic: string }
  notebooks: { param: string; label: string; accountId: string; defaultCode: string; used: string | null }[]
  accounts: SelectOption[]
  bankConfigured: boolean
  urls: { submit: string; checks: string; consignors: string }
}

const LABELS = { beneficiaryName: 'Bénéficiaire', iban: 'IBAN', bic: 'BIC' }

export default function Show({ settings, notebooks, accounts, bankConfigured, urls }: Props) {
  const { data, errors, set, bind, onSubmit, dirty, processing } = useRecordForm({
    initial: { ...settings, accountIds: notebooks.map(({ accountId }) => accountId) },
    payload: (values) => ({
      shop_setting: {
        beneficiary_name: values.beneficiaryName,
        iban: values.iban,
        bic: values.bic,
        ...Object.fromEntries(notebooks.map(({ param }, index) => [param, values.accountIds[index]])),
      },
    }),
    method: 'patch',
    url: urls.submit,
  })
  return (
    <>
      <Head title="Carnets de l’épicerie" />
      <PageHeader
        crumbs={[{ label: 'Dépôt-vente', href: urls.consignors }, { label: 'Carnets de l’épicerie' }]}
        title="Carnets de l’épicerie"
        phrase="Le compte vers lequel pointent tous les QR imprimés sur les feuilles, celles des artisans comprises."
        actions={
          <Link className="ui-btn" href={urls.checks}>
            Contrôle mensuel
          </Link>
        }
      />
      <UnsavedGuard dirty={dirty} />
      <div className="ui-stack">
        {!bankConfigured && <Notice tone="todo">Tant que le bénéficiaire et l’IBAN manquent, les feuilles s’impriment sans QR.</Notice>}
        <form className="ui-form" onSubmit={onSubmit} noValidate>
          <FormErrors errors={errors} labels={LABELS} />
          <FormSection title="Le compte en banque" hint="La fondation encaisse, puis règle chaque artisan sur son relevé.">
            <TextField label={LABELS.beneficiaryName} maxLength={70} placeholder="Fondation Les 4 Sources" {...bind('beneficiaryName')} />
            <div className="ui-form-row">
              <TextField label={LABELS.iban} placeholder="BE68 5390 0754 7034" {...bind('iban')} />
              <TextField label={LABELS.bic} hint="Facultatif, mais certaines applis bancaires le préfèrent." {...bind('bic')} />
            </div>
          </FormSection>
          <FormSection title="Comptes de produit" hint="Les règles d’affectation par mot-clé proposent ces comptes.">
            {notebooks.map(({ param, label, defaultCode, used }, index) => (
              <SearchableSelect
                key={param}
                label={label}
                options={accounts}
                value={data.accountIds[index]}
                clearable
                placeholder={`Par défaut (${defaultCode})`}
                hint={used ? `Utilisé : ${used}` : `Aucun compte ${defaultCode} au plan comptable : pas de règle pour ce carnet.`}
                onChange={(accountId) => set({ accountIds: data.accountIds.map((other, rank) => (rank === index ? accountId : other)) })}
              />
            ))}
          </FormSection>
          <FormActions>
            <Button type="submit" variant="primary" loading={processing}>
              Enregistrer
            </Button>
          </FormActions>
        </form>
      </div>
    </>
  )
}
