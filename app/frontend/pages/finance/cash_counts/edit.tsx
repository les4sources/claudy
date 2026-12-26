// REPRENDRE UN COMPTAGE resté en brouillon. Rendu par `Finance::CashCountsController#edit`.
import { Head } from '@inertiajs/react'

import { CashCountForm, type CashCountFormProps } from '../../../components/finance/CashCountForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Notice, PageHeader } from '../../../components/ui'

export default function Edit({ guide, ...form }: CashCountFormProps & { guide: GuideProps }) {
  return (
    <>
      <Head title="Reprendre le comptage" />
      <PageHeader dense title="Reprendre le comptage" crumbs={[{ label: 'Comptages', href: form.urls.index }, { label: 'Reprendre le comptage' }]} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Notice tone="todo" title="Brouillon">
          Ce comptage n’est pas validé : son écart n’est pas figé et rien n’a été écrit en comptabilité. Recompte le tiroir, ou assume l’écart.
        </Notice>
        <CashCountForm {...form} />
      </div>
    </>
  )
}
