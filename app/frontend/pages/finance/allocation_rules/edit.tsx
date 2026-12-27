// Modifier une règle d'affectation. Rendu par
// `Finance::AllocationRulesController#edit`.
import { Head } from '@inertiajs/react'

import { AllocationRuleForm, type AllocationRuleFormProps } from '../../../components/finance/AllocationRuleForm'
import { ActionButton, PageHeader } from '../../../components/ui'

export default function Edit({ title, ...props }: AllocationRuleFormProps & { title: string }) {
  return (
    <>
      <Head title={`Modifier : ${title}`} />
      <PageHeader
        dense
        crumbs={[{ label: 'Règles d’affectation', href: props.urls.index }, { label: title }]}
        title={title}
        actions={
          props.urls.rule && (
            <ActionButton
              variant="ghost"
              icon="trash"
              method="delete"
              href={props.urls.rule}
              confirm={{ title: `Supprimer « ${title} » ?`, text: 'Elle ne proposera plus rien. Les affectations déjà acceptées restent.', confirmLabel: 'Supprimer', danger: true }}
            >
              Supprimer
            </ActionButton>
          )
        }
      />
      <AllocationRuleForm {...props} />
    </>
  )
}
