// Nouvelle règle. Rendu par `Finance::AllocationRulesController#new`.
import { Head } from '@inertiajs/react'

import { AllocationRuleForm, type AllocationRuleFormProps } from '../../../components/finance/AllocationRuleForm'
import { PageHeader } from '../../../components/ui'

export default function New(props: AllocationRuleFormProps) {
  return (
    <>
      <Head title="Nouvelle règle" />
      <PageHeader dense crumbs={[{ label: 'Règles d’affectation', href: props.urls.index }, { label: 'Nouvelle règle' }]} title="Nouvelle règle" />
      <AllocationRuleForm {...props} />
    </>
  )
}
