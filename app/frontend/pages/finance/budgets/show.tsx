// LE BUDGET DÉTAILLÉ : une structure et une année, pôle par pôle et compte par
// compte, face au réel de référence. Les totaux suivent la saisie. Rendu par
// `Finance::BudgetsController#show`.
import { Head } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { Amount } from '../../../components/finance/Amount'
import { EMPTY_DRAFT, budgetPayload, isTouched, lineErrors, totalDetail, totalsOf, typed, type BudgetRow, type Draft, type NewLine, type Totals } from '../../../components/finance/budget'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Button, Card, Empty, MoneyField, Notice, PageHeader, SearchableSelect, Segmented, Stat, Stats, Table, UnsavedGuard, type Column, type Segment, type SelectOption } from '../../../components/ui'
import { formatEuros, roundToEuro, toCents } from '../../../utils/money'
import { sendVisit } from '../../../utils/visits'

export type Props = {
  guide: GuideProps
  entities: Segment[]
  years: Segment[]
  entityId: number
  entityName: string
  year: number
  draft: boolean
  referenceLabel: string
  pending: { count: number; cents: number; detail: string; url: string }
  groups: { name: string; rows: BudgetRow[] }[]
  teams: SelectOption[]
  accounts: SelectOption[]
  saveUrl: string
}

export default function Show({ guide, entities, years, entityId, entityName, year, draft: proposed, referenceLabel, pending, groups, teams, accounts, saveUrl }: Props) {
  // Une saisie par structure et par année : passer de l'une à l'autre ne perd rien.
  const [drafts, setDrafts] = useState<Record<string, Draft>>({})
  const [busy, setBusy] = useState(false)
  const [asked, setAsked] = useState(false)
  const scope = `${entityId}-${year}`
  const draft = drafts[scope] ?? EMPTY_DRAFT
  const change = (update: (before: Draft) => Draft) => setDrafts((all) => ({ ...all, [scope]: update(all[scope] ?? EMPTY_DRAFT) }))

  const rows = groups.flatMap((group) => group.rows)
  const budgetOf = (row: BudgetRow) => toCents(typed(row, draft))
  const missing = lineErrors(draft.line)
  // Chaque total s'ouvre sur les lignes de la feuille, le réel jusqu'aux écritures.
  const actualOf = (row: BudgetRow) => row.referenceCents
  const amount = (title: string, kind: keyof Totals, of = groups) => (
    <Amount whole cents={totalsOf(of.flatMap((group) => group.rows), budgetOf)[kind]} detail={totalDetail(title, of, kind, budgetOf)} />
  )
  const actual = (title: string, kind: keyof Totals, of = groups) => (
    <>
      {referenceLabel} : <Amount whole cents={totalsOf(of.flatMap((group) => group.rows), actualOf)[kind]} detail={totalDetail(title, of, kind, actualOf, true)} />
    </>
  )

  const save = (event: FormEvent) => {
    event.preventDefault()
    setAsked(true)
    const payload = budgetPayload(rows, draft)
    if (busy || !payload || missing.account || missing.amount) return
    setBusy(true)
    sendVisit('patch', saveUrl, payload)
      .then(() => {
        change(() => EMPTY_DRAFT)
        setAsked(false)
      })
      // Refusé ou coupé : `Flash` l'a dit, la saisie reste.
      .catch(() => undefined)
      .finally(() => setBusy(false))
  }

  return (
    <>
      <Head title={`Budget ${year}`} />
      <UnsavedGuard dirty={Object.values(drafts).some(isTouched) && !busy} />
      <PageHeader dense title={`Budget ${year}`} phrase={entityName} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-tags">
          <Segmented label="Structure" items={entities} />
          <Segmented label="Année" items={years} />
        </div>
        {proposed && (
          <Notice tone="todo" title={`Brouillon : rien n’est encore enregistré pour ${entityName}`}>
            Chaque case propose le {referenceLabel}, arrondi à l’euro. Corrige ce qui va changer, vide une case pour retirer la ligne, puis enregistre.
          </Notice>
        )}
        {pending.count > 0 && (
          <Notice action={<Button href={pending.url}>Les affecter</Button>}>
            {pending.count === 1 ? '1 ligne de trésorerie attend' : `${pending.count} lignes de trésorerie attendent`} d’être {pending.count === 1 ? 'affectée' : 'affectées'} (
            <Amount cents={pending.cents} detail={pending.detail} whole /> nets) : leur argent n’est dans aucun compte, donc pas dans le réel ci-dessous.
          </Notice>
        )}
        <Stats label="En résumé">
          <Stat label="Produits prévus" value={amount('Produits prévus', 'revenue')} sub={actual('Produits réels', 'revenue')} />
          <Stat label="Charges prévues" value={amount('Charges prévues', 'expense')} sub={actual('Charges réelles', 'expense')} />
          <Stat label="Résultat prévu" value={amount('Résultat prévu', 'net')} sub={actual('Résultat réel', 'net')} />
        </Stats>
        <form className="ui-stack" onSubmit={save} noValidate>
          {groups.length === 0 && (
            <Empty title="Rien de prévu, et aucun mouvement sur la période de référence">Ajoute une première ligne ci-dessous.</Empty>
          )}
          {groups.map((group) => (
            <Card
              key={`${scope}-${group.name}`}
              title={group.name}
              sub={
                <>
                  Résultat prévu : {amount('Résultat prévu', 'net', [group])} ({actual('Résultat réel', 'net', [group])})
                </>
              }
            >
              <Table
                caption={`Budget ${year}, ${group.name}`}
                columns={columns({ year, groupName: group.name, draft, set: (key, text) => change((before) => ({ ...before, amounts: { ...before.amounts, [key]: text } })) })}
                rows={group.rows}
                rowKey={(row) => row.key}
              />
            </Card>
          ))}
          <Card title="Ajouter une ligne" sub="Un compte qui n’a pas bougé sur la période de référence, ou un nouveau pôle.">
            <LineFields
              key={scope}
              line={draft.line}
              teams={teams}
              accounts={accounts}
              errors={asked ? missing : {}}
              onChange={(line) => change((before) => ({ ...before, line: { ...before.line, ...line } }))}
            />
          </Card>
          <div className="ui-bk-save">
            <p className="ui-hint">Montants annuels, toujours en positif : c’est le compte qui dit s’il s’agit d’une charge ou d’un produit.</p>
            <Button type="submit" variant="primary" loading={busy}>
              {proposed ? `Enregistrer le budget ${year}` : 'Enregistrer les changements'}
            </Button>
          </div>
        </form>
      </div>
    </>
  )
}

const columns = ({ year, groupName, draft, set }: { year: number; groupName: string; draft: Draft; set: (key: string, text: string) => void }): Column<BudgetRow>[] => [
  {
    key: 'account',
    label: 'Compte',
    render: (row) => (
      <>
        <span className="ui-bk-code">{row.code}</span> {row.name}
        <span className="ui-bk-under">{row.expense ? 'charge' : 'produit'}</span>
      </>
    ),
  },
  { key: 'reference', label: 'Réel', align: 'right', render: (row) => <Amount whole cents={row.referenceCents} detail={row.detail} /> },
  {
    key: 'budget',
    label: `Budget ${year}`,
    align: 'right',
    render: (row) => (
      <div className="ui-bk-amount">
        <MoneyField hideLabel label={`Budget ${year}, ${groupName}, ${row.code} ${row.name}`} value={typed(row, draft)} onChange={(event) => set(row.key, event.target.value)} />
      </div>
    ),
  },
  { key: 'gap', label: 'Écart', align: 'right', render: (row) => <Gap cents={toCents(typed(row, draft))} referenceCents={row.referenceCents} /> },
]

// L'écart à l'euro : le brouillon arrondit le réel, ses centimes ne sont pas un écart.
function Gap({ cents, referenceCents }: { cents: number | null; referenceCents: number }) {
  if (cents === null) return '—'
  const gap = roundToEuro(cents) - roundToEuro(referenceCents)
  if (gap === 0) return <span className="ui-muted">Pareil</span>
  return `${gap > 0 ? '+' : ''}${formatEuros(gap)}`
}

function LineFields({
  line,
  teams,
  accounts,
  errors,
  onChange,
}: {
  line: NewLine
  teams: SelectOption[]
  accounts: SelectOption[]
  errors: { account?: string; amount?: string }
  onChange: (change: Partial<NewLine>) => void
}) {
  return (
    <div className="ui-bk-newline">
      <SearchableSelect label="Pôle" clearable options={teams} value={line.teamId} placeholder="Sans pôle" onChange={(teamId) => onChange({ teamId })} />
      <SearchableSelect label="Compte" clearable options={accounts} value={line.accountId} placeholder="Choisir un compte" error={errors.account} onChange={(accountId) => onChange({ accountId })} />
      <MoneyField label="Montant" value={line.amount} placeholder="1 200" error={errors.amount} onChange={(event) => onChange({ amount: event.target.value })} />
    </div>
  )
}
