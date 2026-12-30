// PRÉPARER LE PV ANNUEL : la réunion qui approuve les comptes d'un exercice.
// Claudy en écrit le procès-verbal dans Documents. Rendu par
// `Finance::AnnualMinutesController#new`.
import { Head, Link } from '@inertiajs/react'

import { AnnualMinutesForm, type AnnualMinutesFormProps } from '../../../components/finance/AnnualMinutesForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Notice, PageHeader } from '../../../components/ui'

type Props = AnnualMinutesFormProps & {
  guide: GuideProps
  entityName: string
  warnings: string[]
  existing: { id: number; name: string; date: string; url: string }[]
}

export default function New({ guide, entityName, warnings, existing, ...form }: Props) {
  const title = `Préparer le PV des comptes ${form.yearLabel}`
  return (
    <>
      <Head title={title} />
      <PageHeader dense title={title} phrase={entityName} crumbs={[{ label: 'Comptes annuels', href: form.urls.accounts }, { label: 'Préparer le PV' }]} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {existing.length > 0 && (
          <Notice tone="info" title="Un PV existe déjà pour cet exercice">
            {existing.map((file) => (
              <div key={file.id}>
                <Link href={file.url}>{file.name}</Link>, préparé le {file.date}
              </div>
            ))}
            En préparer un autre crée un second document : celui-ci reste tel quel.
          </Notice>
        )}
        {warnings.length > 0 && (
          <Notice tone="todo" title="Les comptes ne sont pas prêts à être approuvés">
            {warnings.map((warning) => (
              <div key={warning}>{warning}</div>
            ))}
            Tu peux préparer le PV maintenant ; ces points y seront rappelés, et les chiffres resteront ceux d’aujourd’hui.
          </Notice>
        )}
        <AnnualMinutesForm {...form} />
      </div>
    </>
  )
}
