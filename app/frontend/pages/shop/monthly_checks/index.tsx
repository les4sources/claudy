// L'historique du contrôle mensuel des carnets : l'écart figé de chaque mois, et
// leur cumul. Rendu par `Shop::MonthlyChecksController#index`
// (`Settings::ShopMonthlyCheckProps`).
import { Head, Link } from '@inertiajs/react'

import { Gap } from '../../../components/settings/Gap'
import { PageHeader, Status, Table } from '../../../components/ui'

type CheckState = { state: 'todo' | 'draft' | 'validated'; gapCents?: number }

export type Props = {
  notebooks: { channel: string; label: string; totalCents: number }[]
  months: { key: string; label: string; url: string; checks: CheckState[] }[]
  next: { label: string; url: string }
  consignorsUrl: string
}

export default function Index({ notebooks, months, next, consignorsUrl }: Props) {
  return (
    <>
      <Head title="Contrôle mensuel des carnets" />
      <PageHeader
        crumbs={[{ label: 'Dépôt-vente', href: consignorsUrl }, { label: 'Contrôle mensuel' }]}
        title="Contrôle mensuel des carnets"
        phrase="Une minute par mois et par carnet : trois totaux, et Claudy met en face ce que la banque a reçu."
        actions={
          <Link className="ui-btn ui-btn-p" href={next.url}>
            Contrôler {next.label}
          </Link>
        }
      />
      <div className="ui-stack">
        <section className="ui-card ui-list-card" aria-label="Les mois">
          <Table
            caption="Les écarts de chaque mois"
            rows={months}
            rowKey={(month) => month.key}
            columns={[
              { key: 'month', label: 'Mois', render: ({ label, url }) => <Link href={url}>{label}</Link> },
              ...notebooks.map(({ channel, label }, index) => ({
                key: channel,
                label,
                align: 'right' as const,
                render: ({ checks }: Props['months'][number]) => <CheckCell {...checks[index]} />,
              })),
            ]}
            totals={{ label: 'Écarts cumulés', values: Object.fromEntries(notebooks.map(({ channel, totalCents }) => [channel, <Gap key={channel} cents={totalCents} />])) }}
          />
        </section>
        <p className="ui-hint">
          Écart positif : noté plus que ce qui est entré (impayé, mauvais QR, espèces manquantes). Négatif : entré plus que noté. Il se fige à la validation, et seuls les mois validés comptent dans le cumul.
          L’artisanat se contrôle sur le relevé de chaque artisan.
        </p>
      </div>
    </>
  )
}

function CheckCell({ state, gapCents = 0 }: CheckState) {
  if (state === 'validated') return <Gap cents={gapCents} />
  return <Status kind={state === 'draft' ? 'pre' : 'todo'} label={state === 'draft' ? 'Brouillon' : 'À faire'} />
}
