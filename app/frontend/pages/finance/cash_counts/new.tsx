// COMPTER LA CAISSE. Rendu par `Finance::CashCountsController#new`.
import { Head } from '@inertiajs/react'

import { CashCountForm, type CashCountFormProps } from '../../../components/finance/CashCountForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Empty, PageHeader } from '../../../components/ui'

export default function New({ guide, ...form }: CashCountFormProps & { guide: GuideProps }) {
  return (
    <>
      <Head title="Compter la caisse" />
      <PageHeader dense title="Compter la caisse" crumbs={[{ label: 'Comptages', href: form.urls.index }, { label: 'Compter la caisse' }]} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {form.account === null ? (
          <Empty title="Aucune caisse active">Le comptage porte sur le compte de trésorerie de type « Caisse ».</Empty>
        ) : (
          <CashCountForm {...form} />
        )}
      </div>
    </>
  )
}
