// « Mes notes de frais » (Michael 2026-12-09) : celles qui attendent la compta
// ou leur paiement, puis les réglées et les refusées, avec une phrase qui dit
// ce qu'on peut encore y faire. Rendu par `MyExpenseReportsController#index`.
import { Head, Link } from '@inertiajs/react'

import type { ReportSummary } from '../../components/expense_reports/types'
import { Button, Card, Empty, Icon, Money, PageHeader, Status } from '../../components/ui'
import { formatCents } from '../../utils/money'

export type Props = {
  hasMember: boolean
  openReports: ReportSummary[]
  closedReports: ReportSummary[]
  newUrls: { expenses: string; mileage: string } | null
}

export default function Index({ hasMember, openReports, closedReports, newUrls }: Props) {
  const owed = openReports.reduce((sum, report) => sum + report.totalCents, 0)
  const phrase = !hasMember
    ? 'Ton compte n’est rattaché à aucun membre.'
    : openReports.length === 0
      ? 'Rien en attente : tout ce que tu as remis est réglé.'
      : `${openReports.length === 1 ? 'Une note' : `${openReports.length} notes`} en cours, ${formatCents(owed)} encore à te rembourser.`
  return (
    <>
      <Head title="Mes notes de frais" />
      <PageHeader
        over="Mon espace"
        title="Mes notes de frais"
        phrase={phrase}
        actions={
          newUrls && (
            <>
              <Button variant="primary" icon="plus" href={newUrls.expenses}>
                Note de frais
              </Button>
              <Button icon="plus" href={newUrls.mileage}>
                Note de mission
              </Button>
            </>
          )
        }
      />
      {hasMember && (
        <div className="ui-stack">
          <ReportCard title="En cours" reports={openReports} empty="Aucune note en cours." />
          <ReportCard title="Réglées et refusées" reports={closedReports} empty="Aucune note réglée pour l’instant." />
        </div>
      )}
    </>
  )
}

function ReportCard({ title, reports, empty }: { title: string; reports: ReportSummary[]; empty: string }) {
  return (
    <Card title={title} badge={reports.length || undefined}>
      {reports.length === 0 ? (
        <Empty>{empty}</Empty>
      ) : (
        <div className="ui-rows">
          {reports.map((report) => (
            <div className="ui-row" key={report.id}>
              <span className="ui-row-ico ui-fam-money">
                <Icon name="receipt" size={16} />
              </span>
              <span className="ui-row-m">
                <Link className="ui-row-t" href={report.url}>
                  {report.title}
                </Link>
                <span className="ui-row-s">{report.details}</span>
                <span className="ui-row-s">{report.hint}</span>
                <Status {...report.status} />
              </span>
              {report.editUrl && (
                <span className="ui-row-act">
                  <Link className="ui-btn ui-btn-s" href={report.editUrl}>
                    <Icon name="pencil" size={16} />
                    Modifier
                  </Link>
                </span>
              )}
              <Money cents={report.totalCents} strong />
            </div>
          ))}
        </div>
      )}
    </Card>
  )
}
