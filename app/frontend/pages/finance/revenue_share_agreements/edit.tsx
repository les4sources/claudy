// Modifier un accord de partage. Rendu par
// `Finance::RevenueShareAgreementsController#edit`.
import { Head } from '@inertiajs/react'

import { AgreementForm, type AgreementFormProps } from '../../../components/finance/AgreementForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { PageHeader } from '../../../components/ui'

export default function Edit({ title, guide, ...props }: AgreementFormProps & { title: string; guide: GuideProps }) {
  return (
    <>
      <Head title={`Modifier ${title}`} />
      <PageHeader dense crumbs={[{ label: 'Partages de revenus', href: props.urls.index }, { label: title }]} title={title} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <AgreementForm {...props} />
      </div>
    </>
  )
}
