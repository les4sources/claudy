// LES COMPTES ANNUELS : le bilan, le compte de résultats et l'affectation d'un
// exercice au schéma abrégé de la BNB, en regard du précédent. Rendu par
// `Finance::AnnualAccountsController#show`.
import { Head } from '@inertiajs/react'

import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, CheckboxField, Empty, Money, Notice, PageHeader, SearchableSelect, Stat, Stats, Table, type Column, type SelectOption } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type AccountRow = { id: number; code: string; name: string; cents: number | null; previousCents: number | null; url: string }
type StatementRow = { code: string; label: string; level: number; kind: 'section' | 'total' | 'line'; cents: number | null; previousCents: number | null; accounts: AccountRow[] }
type Statement = { rows: StatementRow[]; total: { label: string; cents: number; previousCents: number | null } | null }

export type Accounts = {
  title: string
  entityName: string
  schema: string
  period: string
  yearLabel: string
  previousLabel: string | null
  warnings: string[]
  balanced: boolean
  assetsCents: number
  liabilitiesCents: number
  resultCents: number
  statements: { assets: Statement; liabilities: Statement; income: Statement; appropriation: Statement }
  urls: { csv: string; export: string; closing: string | null }
}

export type Props = { guide: GuideProps; years: SelectOption[]; yearId: string; detail: boolean; accounts: Accounts | null }

export default function Show({ guide, years, yearId, detail, accounts }: Props) {
  return (
    <>
      <Head title={accounts?.title ?? 'Comptes annuels'} />
      <PageHeader
        dense
        title={accounts?.title ?? 'Comptes annuels'}
        phrase={accounts?.entityName}
        actions={
          accounts && (
            <>
              <Button href={accounts.urls.csv} icon="download">
                Exporter en CSV
              </Button>
              <Button href={accounts.urls.export}>Export pour le comptable</Button>
            </>
          )
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {!accounts ? (
          <Empty title="Aucun exercice">Crée-le d’abord dans Exercices.</Empty>
        ) : (
          <>
            <FilterForm key={`${yearId}|${detail}`} compact label="Choisir l’exercice" submitLabel="Afficher" values={{ fiscal_year_id: yearId, detail: detail ? '1' : '' }}>
              {(draft, set) => (
                <>
                  <SearchableSelect label="Exercice" options={years} value={draft.fiscal_year_id} onChange={set('fiscal_year_id')} />
                  <CheckboxField label="Détail par compte" checked={draft.detail === '1'} onChange={(event) => set('detail')(event.target.checked ? '1' : '')} />
                </>
              )}
            </FilterForm>
            <p className="ui-hint">
              {accounts.schema} · montants en euros · exercice {accounts.period}
              {accounts.previousLabel && ` · en gris, l’exercice ${accounts.previousLabel}`}
            </p>
            {accounts.warnings.length > 0 && (
              <Notice tone="todo" title="À savoir avant de lire ces comptes">
                {accounts.warnings.map((warning) => (
                  <div key={warning}>{warning}</div>
                ))}
              </Notice>
            )}
            {!accounts.balanced && (
              <Notice tone="no" title="Le bilan n’est pas équilibré">
                {formatCents(accounts.assetsCents - accounts.liabilitiesCents)} séparent l’actif du passif.
              </Notice>
            )}
            <Stats label="En résumé">
              <Stat label="Total de l’actif" value={formatCents(accounts.assetsCents)} />
              <Stat label="Total du passif" value={formatCents(accounts.liabilitiesCents)} />
              <Stat label="Résultat de l’exercice" value={formatCents(accounts.resultCents)} />
            </Stats>
            <div className="ui-bk-halves">
              <StatementCard title="Actif" statement={accounts.statements.assets} accounts={accounts} />
              <StatementCard title="Passif" statement={accounts.statements.liabilities} accounts={accounts} />
            </div>
            <StatementCard title="Compte de résultats" statement={accounts.statements.income} accounts={accounts} />
            <StatementCard title="Affectations et prélèvements" statement={accounts.statements.appropriation} accounts={accounts} />
            {accounts.urls.closing && (
              <p className="ui-body">
                L’exercice est ouvert : <a href={accounts.urls.closing}>voir ce que donnerait sa clôture</a>.
              </p>
            )}
          </>
        )}
      </div>
    </>
  )
}

type Line = { key: string; kind: 'section' | 'total' | 'line' | 'account'; code: string; label: string; level: number; cents: number | null; previousCents: number | null; url?: string }

// Une rubrique, puis ses comptes quand le détail est demandé.
function linesOf(rows: StatementRow[]): Line[] {
  return rows.flatMap((row, index) => [
    { ...row, key: `r${index}` },
    ...row.accounts.map((account) => ({ ...account, key: `r${index}-${account.id}`, kind: 'account' as const, label: `${account.code} ${account.name}`, code: '', level: row.level + 1 })),
  ])
}

function StatementCard({ title, statement, accounts }: { title: string; statement: Statement; accounts: Accounts }) {
  const { total } = statement
  // Une rubrique sans montant se dit ; un compte sans mouvement se tait.
  const money = (line: Line, cents: number | null) => (line.kind === 'section' ? null : cents === null ? (line.kind === 'account' ? null : '—') : <Money cents={cents} />)
  const columns: Column<Line>[] = [
    { key: 'code', label: 'Code', mobile: 'hide', render: (line) => <span className="ui-bk-code">{line.code}</span> },
    {
      key: 'label',
      label: 'Rubrique',
      mobile: 'title',
      render: (line) => <span style={{ display: 'block', paddingLeft: line.level * 16 }}>{line.url ? <a href={line.url}>{line.label}</a> : line.label}</span>,
    },
    { key: 'now', label: accounts.yearLabel, align: 'right', mobile: 'aside', render: (line) => money(line, line.cents) },
    { key: 'before', label: accounts.previousLabel ?? 'N-1', align: 'right', render: (line) => money(line, line.previousCents) },
  ]
  return (
    <Card title={title}>
      <div className="ui-bk-bnb">
        <Table
          caption={title}
          columns={columns}
          rows={linesOf(statement.rows)}
          rowKey={(line) => line.key}
          rowClass={(line) => (line.kind === 'line' ? undefined : `is-${line.kind}`)}
          totals={
            total
              ? { label: '', values: { label: total.label, now: <Money cents={total.cents} strong />, before: total.previousCents === null ? '—' : <Money cents={total.previousCents} /> } }
              : undefined
          }
        />
      </div>
    </Card>
  )
}
