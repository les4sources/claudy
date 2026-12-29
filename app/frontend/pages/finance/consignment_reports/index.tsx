// DÉPÔT-VENTE : qui a déclaré ses ventes du mois, qui reste muet. Rendu par
// `Finance::ConsignmentReportsController#index`.
import { Head, Link } from '@inertiajs/react'

import { Amount, parts } from '../../../components/finance/Amount'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { PeriodArrows } from '../../../components/finance/PeriodArrows'
import { ActionButton, Button, Code, Empty, Money, Notice, PageHeader, Stat, Stats, Status, Table, type Column, type StatusKind } from '../../../components/ui'
import { plural } from '../../../utils/plural'

type Report = {
  id: number
  url: string
  consignor: string
  reference: string
  status: { kind: StatusKind; label: string }
  when: string
  settlement: string
  grossCents: number
  commissionCents: number
  netCents: number
  resendUrl: string | null
}

export type Props = {
  guide: GuideProps
  month: { label: string; value: string; previousUrl: string; nextUrl: string }
  reports: Report[]
  totals: { declared: number; grossCents: number; commissionCents: number; netCents: number }
  missing: string[]
  urls: { yearly: string; consignors: string }
}

export default function Index({ guide, month, reports, totals, missing, urls }: Props) {
  const byConsignor = (title: string, key: 'grossCents' | 'netCents') => parts(title, reports.map((report) => [report.consignor, report[key], { href: report.url }]), month.label)
  return (
    <>
      <Head title={`Dépôt-vente, ${month.label}`} />
      <PageHeader
        dense
        title={`Dépôt-vente : ${month.label}`}
        phrase="C’est l’artisan qui déclare ses ventes, depuis le lien reçu par email."
        actions={
          <>
            <PeriodArrows unit="Mois" previousUrl={month.previousUrl} nextUrl={month.nextUrl} />
            <Button variant="ghost" href={urls.consignors}>
              Les artisans
            </Button>
            <Link className="ui-btn" href={urls.yearly}>
              Toute l’année
            </Link>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {missing.length > 0 && (
          <Notice tone="todo" title={`${plural(missing.length, 'artisan')} sans relevé pour ce mois`}>
            {missing.join(', ')} : sous contrat ce mois-là, mais la demande n’a pas encore été lancée.
          </Notice>
        )}
        {reports.length > 0 && (
          <Stats label={`Le dépôt-vente de ${month.label}`}>
            <Stat label="Déclarés" value={`${totals.declared} / ${reports.length}`} />
            <Stat label="Total vendu" value={<Amount cents={totals.grossCents} detail={byConsignor('Total vendu', 'grossCents')} />} />
            <Stat label="Part des artisans" value={<Amount cents={totals.netCents} detail={byConsignor('Part des artisans', 'netCents')} />} />
          </Stats>
        )}
        <section className="ui-card ui-list-card" aria-label="Les relevés du mois">
          <Table
            caption={`Les relevés de ${month.label}`}
            rows={reports}
            rowKey={(report) => report.id}
            columns={COLUMNS}
            empty={<Empty title={`Aucun relevé pour ${month.label}`}>Les relevés naissent avec la demande envoyée aux artisans.</Empty>}
          />
        </section>
        <p className="ui-hint">
          Les demandes du mois s’envoient avec <Code>{`rake consignment:request MONTH=${month.value} APPLY=1`}</Code>. Sans <Code>APPLY=1</Code>, rien n’est écrit ni envoyé.
        </p>
      </div>
    </>
  )
}

const COLUMNS: Column<Report>[] = [
  {
    key: 'consignor',
    label: 'Artisan',
    render: (report) => (
      <>
        <Link className="ui-row-t" href={report.url}>
          {report.consignor}
        </Link>
        <div className="ui-xp-sub">
          {report.reference} · {report.settlement}
        </div>
      </>
    ),
  },
  {
    key: 'status',
    label: 'État',
    mobile: 'bare',
    render: (report) => (
      <>
        <Status {...report.status} />
        <div className="ui-xp-sub">{report.when}</div>
      </>
    ),
  },
  { key: 'gross', label: 'Vendu', align: 'right', render: (report) => <Money cents={report.grossCents} /> },
  { key: 'commission', label: 'Commission', align: 'right', render: (report) => <Money cents={report.commissionCents} /> },
  { key: 'net', label: 'Net artisan', align: 'right', mobile: 'aside', render: (report) => <Money cents={report.netCents} strong /> },
  {
    key: 'actions',
    label: 'Gestes',
    align: 'right',
    actions: true,
    render: (report) =>
      report.resendUrl && (
        <ActionButton
          small
          variant="ghost"
          href={report.resendUrl}
          confirm={{ title: `Renvoyer la demande à ${report.consignor} ?`, text: 'Un email part avec le lien pour déclarer ses ventes.', confirmLabel: 'Renvoyer la demande' }}
        >
          Renvoyer la demande
        </ActionButton>
      ),
  },
]
