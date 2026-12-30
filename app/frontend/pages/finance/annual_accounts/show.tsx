// LES COMPTES ANNUELS : le bilan, le compte de résultats et l'affectation d'un
// exercice au schéma abrégé de la BNB, en regard du précédent. Rendu par
// `Finance::AnnualAccountsController#show`.
import { Head } from '@inertiajs/react'
import type { ReactNode } from 'react'

import { Amount, parts, type Detail, type DetailSource } from '../../../components/finance/Amount'
import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, CheckboxField, Empty, Notice, PageHeader, SearchableSelect, Segmented, Stat, Stats, Table, type Column, type SelectOption } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Details = { now: DetailSource | null; previous: DetailSource | null }
type AccountRow = { id: number; code: string; name: string; cents: number | null; previousCents: number | null; url: string; details: Details }
type StatementRow = {
  code: string
  label: string
  level: number
  kind: 'section' | 'total' | 'line'
  key: string | null
  cents: number | null
  previousCents: number | null
  // Une charge se retranche des totaux qui la suivent.
  charge: boolean
  accounts: AccountRow[]
  details: Details | null
}
type Statement = { rows: StatementRow[]; total: { label: string; cents: number | null; previousCents: number | null } | null }

// Les comptes approuvés d'un exercice repris, et ce qui les sépare du grand livre.
type GapRow = { id: number; code: string; name: string; approvedCents: number; ledgerCents: number; gapCents: number; details: { approved: Detail; ledger: DetailSource; gap: Detail } }
type Approval = {
  source: string
  approvedOn: string | null
  note: string | null
  // La page montre-t-elle les comptes approuvés (vrai) ou le grand livre ?
  reading: boolean
  approvedResultCents: number
  ledgerResultCents: number
  resultGapCents: number
  ledgerResultDetail: DetailSource
  income: GapRow[]
  // `null` : le bilan approuvé n'a pas été enregistré.
  balance: GapRow[] | null
  urls: { approved: string; ledger: string }
}

export type Accounts = {
  title: string
  entityName: string
  schema: string
  period: string
  yearLabel: string
  previousLabel: string | null
  previousApproved: boolean
  warnings: string[]
  balanced: boolean
  approval: Approval | null
  // `null` : le bilan approuvé n'a pas été enregistré.
  assetsCents: number | null
  liabilitiesCents: number | null
  resultCents: number
  showAccounts: boolean
  statements: { assets: Statement; liabilities: Statement; income: Statement; appropriation: Statement }
  urls: { csv: string; export: string; minutes: string | null; closing: string | null }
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
              {accounts.urls.minutes && (
                <Button href={accounts.urls.minutes} variant="primary" icon="file">
                  Préparer le PV
                </Button>
              )}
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
            {accounts.approval && (
              <Segmented
                label="D’où viennent les chiffres"
                items={[
                  { label: 'Comptes approuvés', href: accounts.approval.urls.approved, current: accounts.approval.reading },
                  { label: 'Grand livre de Claudy', href: accounts.approval.urls.ledger, current: !accounts.approval.reading },
                ]}
              />
            )}
            <p className="ui-hint">
              {accounts.schema} · montants en euros · exercice {accounts.period}
              {accounts.previousLabel && ` · en gris, l’exercice ${accounts.previousLabel}${accounts.previousApproved ? ' d’après ses comptes approuvés' : ''}`}
            </p>
            {accounts.approval && <ApprovalNotice approval={accounts.approval} />}
            {accounts.warnings.length > 0 && (
              <Notice tone="todo" title="À savoir avant de lire ces comptes">
                {accounts.warnings.map((warning) => (
                  <div key={warning}>{warning}</div>
                ))}
              </Notice>
            )}
            {!accounts.balanced && (
              <Notice tone="no" title="Le bilan n’est pas équilibré">
                {formatCents((accounts.assetsCents ?? 0) - (accounts.liabilitiesCents ?? 0))} séparent l’actif du passif.
              </Notice>
            )}
            <Stats label="En résumé">
              <Stat label="Total de l’actif" value={accounts.assetsCents === null ? '—' : <Amount cents={accounts.assetsCents} detail={rubrics('Total de l’actif', accounts.statements.assets.rows, 'cents')} />} />
              <Stat label="Total du passif" value={accounts.liabilitiesCents === null ? '—' : <Amount cents={accounts.liabilitiesCents} detail={rubrics('Total du passif', accounts.statements.liabilities.rows, 'cents')} />} />
              <Stat label="Résultat de l’exercice" value={<Amount cents={accounts.resultCents} detail={resultDetail(accounts, 'cents')} />} />
            </Stats>
            {accounts.approval && <GapCard approval={accounts.approval} />}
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

// --- Comptes approuvés et grand livre -------------------------------------

function ApprovalNotice({ approval }: { approval: Approval }) {
  const { reading, source, approvedOn, note, approvedResultCents, ledgerResultCents, resultGapCents } = approval
  const results =
    resultGapCents === 0
      ? `Le résultat est le même des deux côtés : ${formatCents(approvedResultCents)}.`
      : `Résultat approuvé : ${formatCents(approvedResultCents)}. Au grand livre : ${formatCents(ledgerResultCents)}.`
  return (
    <Notice tone={reading ? 'info' : 'todo'} title={reading ? 'Tu lis les comptes approuvés' : 'Tu lis le grand livre, pas les comptes approuvés'}>
      <div>
        Source : {source}
        {approvedOn && `, approuvés le ${approvedOn}`}. {results}
      </div>
      {note && <div>{note}</div>}
    </Notice>
  )
}

function GapCard({ approval }: { approval: Approval }) {
  const { income, balance, ledgerResultDetail } = approval
  const gapDetail = parts('Écart de résultat', income.map((row) => [`${row.code} ${row.name}`, row.gapCents, row.details.gap]))
  const approvedDetail = parts('Résultat approuvé', [
    ['Au grand livre de Claudy', approval.ledgerResultCents, ledgerResultDetail],
    ['Écart avec les comptes approuvés', approval.resultGapCents, gapDetail],
  ])
  if (income.length === 0 && !balance?.length) return <Notice tone="ok">{balance ? 'Le grand livre redonne les comptes approuvés, compte par compte.' : 'Charges et produits : le grand livre redonne les comptes approuvés.'}</Notice>
  return (
    <Card title="Écart avec le grand livre" sub="Seulement les comptes qui diffèrent. Aucune écriture passée n’a été changée.">
      <div className="ui-stack">
        {income.length > 0 && (
          <GapTable
            title="Compte de résultats"
            hint="Un produit en positif, une charge en négatif."
            rows={income}
            total={{
              approved: <Amount cents={approval.approvedResultCents} detail={approvedDetail} strong />,
              ledger: <Amount cents={approval.ledgerResultCents} detail={ledgerResultDetail} strong />,
              gap: <Amount cents={approval.resultGapCents} detail={gapDetail} signed strong />,
            }}
          />
        )}
        {balance && balance.length > 0 && <GapTable title="Bilan" hint="L’actif en positif, le passif en négatif." rows={balance} />}
      </div>
    </Card>
  )
}

function GapTable({ title, hint, rows, total }: { title: string; hint: string; rows: GapRow[]; total?: Record<'approved' | 'ledger' | 'gap', ReactNode> }) {
  const columns: Column<GapRow>[] = [
    {
      key: 'account',
      label: title,
      mobile: 'title',
      render: (row) => (
        <>
          <span className="ui-bk-code">{row.code}</span> {row.name}
        </>
      ),
    },
    { key: 'approved', label: 'Approuvé', align: 'right', render: (row) => <Amount cents={row.approvedCents} detail={row.details.approved} /> },
    { key: 'ledger', label: 'Grand livre', align: 'right', render: (row) => <Amount cents={row.ledgerCents} detail={row.details.ledger} /> },
    { key: 'gap', label: 'Écart', align: 'right', mobile: 'aside', render: (row) => <Amount cents={row.gapCents} detail={row.details.gap} signed /> },
  ]
  return (
    <div>
      <Table
        caption={`Écarts : ${title.toLowerCase()}`}
        columns={columns}
        rows={rows}
        rowKey={(row) => row.id}
        totals={total && { label: 'Résultat de l’exercice, tous comptes compris', values: total }}
      />
      <p className="ui-hint">{hint}</p>
    </div>
  )
}

// --- Ce qu'il y a derrière chaque montant ---------------------------------

type Year = 'cents' | 'previousCents'
const amountOf = (row: { cents: number | null; previousCents: number | null }, year: Year) => row[year] ?? 0
const ofYear = (details: Details | null, year: Year) => (details && (year === 'cents' ? details.now : details.previous)) ?? null

// Les rubriques de premier rang d'un état : elles font son total.
const rubrics = (title: string, rows: StatementRow[], year: Year): Detail =>
  parts(title, rows.flatMap((row, index) => (row.level === 0 && row.kind !== 'section' ? [[row.label, amountOf(row, year), detailOf(rows, index, year)] as [string, number, DetailSource | null]] : [])))

// Une rubrique : ses comptes. Un groupe : ses rubriques. Un résultat : le
// résultat d'avant, et ce qui s'y ajoute ou s'en retranche depuis.
function detailOf(rows: StatementRow[], index: number, year: Year): DetailSource | null {
  const row = rows[index]
  if (row.details) return ofYear(row.details, year)
  if (row.kind === 'section') return null
  if (row.kind === 'line') {
    const [only, ...others] = row.accounts.filter((account) => amountOf(account, year) !== 0)
    if (only && others.length === 0) return ofYear(only.details, year)
    return parts(row.label, row.accounts.map((account) => [`${account.code} ${account.name}`, amountOf(account, year), ofYear(account.details, year)]))
  }
  const members = row.key ? sinceLastResult(rows, index) : children(rows, index)
  return parts(
    row.label,
    members.map((at) => [rows[at].label, amountOf(rows[at], year), detailOf(rows, at, year), rows[at].charge && !row.charge ? 'minus' : undefined]),
  )
}

function children(rows: StatementRow[], index: number) {
  const found: number[] = []
  for (let at = index + 1; at < rows.length && rows[at].level > rows[index].level; at++) if (rows[at].level === rows[index].level + 1) found.push(at)
  return found
}

function sinceLastResult(rows: StatementRow[], index: number) {
  const found: number[] = []
  for (let at = index - 1; at >= 0 && rows[at].kind !== 'section'; at--) {
    if (rows[at].level > 0) continue
    found.unshift(at)
    if (rows[at].kind === 'total' && rows[at].key) break
  }
  return found
}

function resultDetail(accounts: Accounts, year: Year) {
  const { rows } = accounts.statements.income
  const at = rows.findIndex((row) => row.key === 'result')
  return at < 0 ? null : detailOf(rows, at, year)
}

function appropriationDetail(accounts: Accounts, index: number, year: Year): DetailSource | null {
  const { rows } = accounts.statements.appropriation
  const row = rows[index]
  if (row.key === 'result_to_appropriate') return resultDetail(accounts, year)
  if (row.key !== 'to_retain') return ofYear(row.details, year)
  return parts(row.label, rows.slice(0, index).map((part, at) => [part.label, amountOf(part, year), appropriationDetail(accounts, at, year)]))
}

type Line = { key: string; kind: 'section' | 'total' | 'line' | 'account'; code: string; label: string; level: number; cents: number | null; previousCents: number | null; url?: string; details: Details }

// Une rubrique, puis ses comptes quand le détail est demandé.
function linesOf(rows: StatementRow[], showAccounts: boolean, detail: (index: number, year: Year) => DetailSource | null): Line[] {
  return rows.flatMap((row, index) => [
    { ...row, key: `r${index}`, details: { now: detail(index, 'cents') ?? '', previous: detail(index, 'previousCents') } },
    ...(showAccounts ? row.accounts : []).map((account) => ({ ...account, key: `r${index}-${account.id}`, kind: 'account' as const, label: `${account.code} ${account.name}`, code: '', level: row.level + 1 })),
  ])
}

function StatementCard({ title, statement, accounts }: { title: string; statement: Statement; accounts: Accounts }) {
  const { total, rows } = statement
  const detail = (index: number, year: Year) => (statement === accounts.statements.appropriation ? appropriationDetail(accounts, index, year) : detailOf(rows, index, year))
  // Une rubrique sans montant se dit ; un compte sans mouvement se tait.
  const money = (line: Line, cents: number | null, source: DetailSource | null) => (line.kind === 'section' ? null : cents === null ? (line.kind === 'account' ? null : '—') : <Amount cents={cents} detail={source} />)
  const columns: Column<Line>[] = [
    { key: 'code', label: 'Code', mobile: 'hide', render: (line) => <span className="ui-bk-code">{line.code}</span> },
    {
      key: 'label',
      label: 'Rubrique',
      mobile: 'title',
      render: (line) => <span style={{ display: 'block', paddingLeft: line.level * 16 }}>{line.url ? <a href={line.url}>{line.label}</a> : line.label}</span>,
    },
    { key: 'now', label: accounts.yearLabel, align: 'right', mobile: 'aside', render: (line) => money(line, line.cents, line.details.now) },
    { key: 'before', label: accounts.previousLabel ?? 'N-1', align: 'right', render: (line) => money(line, line.previousCents, line.details.previous) },
  ]
  return (
    <Card title={title}>
      <div className="ui-bk-bnb">
        <Table
          caption={title}
          columns={columns}
          rows={linesOf(rows, accounts.showAccounts, detail)}
          rowKey={(line) => line.key}
          rowClass={(line) => (line.kind === 'line' ? undefined : `is-${line.kind}`)}
          totals={
            total
              ? { label: '', values: { label: total.label, now: total.cents === null ? '—' : <Amount cents={total.cents} detail={rubrics(total.label, rows, 'cents')} strong />,
                    before: total.previousCents === null ? '—' : <Amount cents={total.previousCents} detail={rubrics(total.label, rows, 'previousCents')} />,
                   } }
              : undefined
          }
        />
      </div>
    </Card>
  )
}
