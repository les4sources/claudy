// UN ACCORD DE PARTAGE : la prochaine période à relever, et ses relevés. Rendu
// par `Finance::RevenueShareAgreementsController#show`.
import { Head, Link } from '@inertiajs/react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { ActionButton, Card, Empty, Facts, Icon, Money, PageHeader, Status, Table, type Column, type StatusKind } from '../../../components/ui'

type Statement = {
  id: number
  period: string
  dates: string
  baseCents: number
  shareCents: number
  status: { kind: StatusKind; label: string }
  url: string
}

export type Props = {
  guide: GuideProps
  agreement: { lodging: string; beneficiary: string; email: string | null; iban: string | null; sharePercent: number; period: string }
  nextPeriod: { label: string; dates: string; from: string } | null
  statements: Statement[]
  urls: { index: string; edit: string; generate: string }
}

export default function Show({ guide, agreement, nextPeriod, statements, urls }: Props) {
  return (
    <>
      <Head title={agreement.lodging} />
      <PageHeader
        dense
        crumbs={[{ label: 'Partages de revenus', href: urls.index }, { label: agreement.lodging }]}
        title={agreement.lodging}
        phrase={`${agreement.sharePercent} % des recettes pour ${agreement.beneficiary}`}
        actions={
          <Link className="ui-btn" href={urls.edit}>
            <Icon name="pencil" size={18} />
            Modifier l’accord
          </Link>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-split">
          <Card title="Les relevés">
            <Table
              caption="Les relevés de cet accord"
              rows={statements}
              rowKey={(statement) => statement.id}
              columns={COLUMNS}
              empty={<Empty>Aucun relevé pour l’instant. Génère celui de la dernière période close.</Empty>}
            />
          </Card>
          <div className="ui-stack">
            <Card title="Prochaine période à relever">
              {nextPeriod ? (
                <>
                  <p className="ui-body">
                    <b>{nextPeriod.label}</b>
                    <br />
                    {nextPeriod.dates}
                  </p>
                  <div className="ui-bk-gestures">
                    <ActionButton variant="primary" href={urls.generate} data={{ period_from: nextPeriod.from }}>
                      Générer le relevé
                    </ActionButton>
                  </div>
                </>
              ) : (
                <p className="ui-body">Toutes les périodes closes sont relevées.</p>
              )}
            </Card>
            <Card title="L’accord">
              <Facts
                items={[
                  { label: 'Bénéficiaire', value: agreement.beneficiary },
                  { label: 'Part reversée', value: `${agreement.sharePercent} %` },
                  { label: 'Périodicité', value: agreement.period },
                  { label: 'Email', value: agreement.email ?? 'Aucun : le relevé ne partira pas tout seul' },
                  { label: 'IBAN', value: agreement.iban },
                ]}
              />
            </Card>
          </div>
        </div>
      </div>
    </>
  )
}

const COLUMNS: Column<Statement>[] = [
  {
    key: 'period',
    label: 'Période',
    render: (statement) => (
      <>
        <Link className="ui-row-t" href={statement.url}>
          {statement.period}
        </Link>
        <div className="ui-xp-sub">{statement.dates}</div>
      </>
    ),
  },
  { key: 'status', label: 'Statut', mobile: 'bare', render: (statement) => <Status {...statement.status} /> },
  { key: 'base', label: 'Base', align: 'right', render: (statement) => <Money cents={statement.baseCents} /> },
  { key: 'share', label: 'Part', align: 'right', mobile: 'aside', render: (statement) => <Money cents={statement.shareCents} strong /> },
]
