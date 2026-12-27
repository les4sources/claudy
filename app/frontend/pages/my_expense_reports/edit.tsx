// Corriger une note que la compta n'a pas encore traitée (Michael 2026-12-09).
// Ni bénéficiaire, ni type, ni compte de charge : la personne corrige ce qu'elle
// a dépensé, pas où la compta le range. Rendu par `MyExpenseReportsController#edit`.
import { Head } from '@inertiajs/react'

import { ReportForm, type ReportFormChoices, type ReportFormData } from '../../components/expense_reports/ReportForm'
import { PageHeader } from '../../components/ui'

export type Props = ReportFormChoices & { report: ReportFormData & { id: number }; url: string; indexUrl: string }

export default function Edit({ report, url, indexUrl, ...choices }: Props) {
  return (
    <>
      <Head title={`Modifier ${report.title}`} />
      <PageHeader
        crumbs={[{ label: 'Mes notes de frais', href: indexUrl }, { label: report.title, href: url }, { label: 'Modifier' }]}
        title={`Modifier ta ${report.title.charAt(0).toLowerCase()}${report.title.slice(1)}`}
        phrase="Tu peux tout corriger tant que la compta ne l’a pas traitée."
      />
      <ReportForm report={report} url={url} cancelUrl={url} {...choices} />
    </>
  )
}
