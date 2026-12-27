// Le budget annuel d'un pôle : deux montants, toutes structures confondues. C'est
// à eux que la page du pôle compare le réel. Rendu par `TeamBudgetsController#edit`
// (`Settings::TeamProps#budget`).
import { Head } from '@inertiajs/react'

import { priceError } from '../../components/settings/fields'
import { useRecordForm } from '../../components/settings/useRecordForm'
import type { Totals } from '../../components/teams/types'
import { Button, FormActions, FormErrors, FormSection, Notice, PageHeader, TextArea, TextField, UnsavedGuard } from '../../components/ui'
import { centsToInput, formatEuros } from '../../utils/money'

export type Props = {
  team: string
  year: number
  budget: Totals & { notes: string }
  // Rien d'enregistré pour cette année : les montants viennent de la précédente.
  fresh: boolean
  reference: Totals | null
  urls: { index: string; team: string; submit: string }
}

const LABELS = { revenue: 'Produits attendus sur l’année (€)', expense: 'Charges prévues sur l’année (€)', notes: 'Notes' }

export default function Edit({ team, year, budget, fresh, reference, urls }: Props) {
  const { errors, bind, onSubmit, dirty, processing } = useRecordForm({
    initial: { revenue: centsToInput(budget.revenueCents), expense: centsToInput(budget.expenseCents), notes: budget.notes },
    check: ({ revenue, expense }) => ({ revenue: priceError(revenue), expense: priceError(expense) }),
    payload: (data) => ({ team_budget: data }),
    method: 'patch',
    url: urls.submit,
  })
  return (
    <>
      <Head title={`Budget ${year}, ${team}`} />
      <PageHeader crumbs={[{ label: 'Pôles', href: urls.index }, { label: team, href: urls.team }, { label: `Budget ${year}` }]} title={`Budget ${year}`} phrase={team} />
      <UnsavedGuard dirty={dirty} />
      <form className="ui-form" onSubmit={onSubmit} noValidate>
        <FormErrors errors={errors} labels={LABELS} />
        {fresh && (
          <Notice>
            {reference
              ? `Prérempli avec le réel ${year - 1} du pôle : ${formatEuros(reference.revenueCents)} de produits, ${formatEuros(reference.expenseCents)} de charges. Corrige ce qui changera cette année.`
              : `Aucune écriture pour ce pôle en ${year - 1} : pars de ce que le pôle prévoit.`}
          </Notice>
        )}
        <FormSection title="Sur l’année">
          <div className="ui-form-row">
            <TextField label={LABELS.revenue} inputMode="decimal" placeholder="0" hint="Ventes, séjours, subsides… Zéro pour un service support." {...bind('revenue')} />
            <TextField label={LABELS.expense} inputMode="decimal" placeholder="0" hint="Achats, services, salaires : tout ce que le pôle dépense." {...bind('expense')} />
          </div>
          <TextArea label={LABELS.notes} rows={3} placeholder="Hypothèses, décision du rassemblement, ce qui est incertain" {...bind('notes')} />
        </FormSection>
        <FormActions>
          <Button type="submit" variant="primary" loading={processing}>
            Enregistrer le budget
          </Button>
          <Button variant="ghost" href={urls.team}>
            Annuler
          </Button>
        </FormActions>
      </form>
    </>
  )
}
