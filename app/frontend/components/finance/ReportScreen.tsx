// L'écran de saisie d'une note de frais côté compta, à la création comme à la
// correction : l'en-tête, l'aide, puis le formulaire partagé avec le membre.
import { Head } from '@inertiajs/react'

import { ReportForm, type ReportFormChoices, type ReportFormData } from '../expense_reports/ReportForm'
import { PageHeader, type SelectOption } from '../ui'
import { PageGuide, type GuideProps } from './PageGuide'

export type ReportScreenProps = ReportFormChoices & {
  report: ReportFormData & { kind: string }
  humans: SelectOption[]
  guide: GuideProps | null
  // Ouverte depuis l'espace d'un membre, qui n'a pas la Comptabilité.
  memberSpace: boolean
  url: string
  cancelUrl: string
}

export function ReportScreen({ title, phrase, extra, guide, memberSpace, ...form }: ReportScreenProps & { title: string; phrase: string; extra?: Record<string, string> }) {
  return (
    <>
      <Head title={title} />
      <PageHeader dense title={title} phrase={phrase} />
      <div className="ui-stack">
        {guide && <PageGuide guide={guide} />}
        <ReportForm {...form} extra={extra} cancelOutside={memberSpace} />
      </div>
    </>
  )
}
