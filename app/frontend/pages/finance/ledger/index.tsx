// LE GRAND LIVRE : toutes les lignes d'un compte, dans l'ordre, avec le solde qui
// court. Rendu par `Finance::LedgerController#index`.
import { Head } from '@inertiajs/react'

import { EntityFilter, ExportButtons, ExportNote, PeriodForm, type BooksScope } from '../../../components/finance/Books'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Empty, Money, PageHeader, SearchableSelect, Stat, Stats, Table, type Column, type SelectOption } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

type Line = {
  id: number
  dateLabel: string
  reference: string
  url: string
  label: string
  thirdParty: string | null
  team: string | null
  debitCents: number
  creditCents: number
  balanceCents: number
}

export type Props = BooksScope & {
  guide: GuideProps
  filter: { accountId: string; thirdPartyId: string }
  accounts: SelectOption[]
  thirdParties: SelectOption[]
  account: { label: string; openingCents: number; closingCents: number; lines: Line[] } | null
}

export default function Index({ guide, filter, accounts, thirdParties, account, ...scope }: Props) {
  return (
    <>
      <Head title="Grand livre" />
      <PageHeader dense title="Grand livre" phrase={account?.label} actions={<ExportButtons scope={scope} />} />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <EntityFilter entities={scope.entities} />
        <PeriodForm period={scope.period} compact={false} extra={{ general_account_id: filter.accountId, third_party_id: filter.thirdPartyId }}>
          {(draft, set) => (
            <>
              <SearchableSelect label="Compte" options={accounts} value={draft.general_account_id} placeholder="Choisir un compte…" onChange={set('general_account_id')} />
              <SearchableSelect label="Tiers" clearable options={thirdParties} value={draft.third_party_id} placeholder="Tous" onChange={set('third_party_id')} />
            </>
          )}
        </PeriodForm>
        <ExportNote scope={scope} />
        {!account ? (
          <Empty title="Choisis un compte pour lire son grand livre">Toutes ses lignes s’affichent dans l’ordre, avec le solde qui court.</Empty>
        ) : account.lines.length === 0 ? (
          <Empty title="Aucun mouvement sur ce compte pour cette période">
            Report au {scope.period.fromLabel} : {formatCents(account.openingCents)}
          </Empty>
        ) : (
          <>
            <Stats label="Soldes du compte">
              <Stat label={`Report au ${scope.period.fromLabel}`} value={formatCents(account.openingCents)} />
              <Stat label={`Solde au ${scope.period.toLabel}`} value={formatCents(account.closingCents)} />
            </Stats>
            <section className="ui-card ui-list-card" aria-label="Les lignes du compte">
              <Table caption={`Grand livre du compte ${account.label}`} columns={COLUMNS} rows={account.lines} rowKey={(line) => line.id} />
            </section>
          </>
        )}
      </div>
    </>
  )
}

const amount = (cents: number) => (cents > 0 ? <Money cents={cents} /> : null)

const COLUMNS: Column<Line>[] = [
  { key: 'date', label: 'Date', mobile: 'line', render: (line) => <span className="ui-nowrap">{line.dateLabel}</span> },
  // La fiche de l'écriture ; pour une opération diverse, la sienne.
  { key: 'entry', label: 'Écriture', render: (line) => <a href={line.url}>{line.reference}</a> },
  { key: 'label', label: 'Libellé', mobile: 'title', render: (line) => line.label },
  { key: 'party', label: 'Tiers', render: (line) => line.thirdParty },
  { key: 'team', label: 'Pôle', render: (line) => line.team },
  { key: 'debit', label: 'Débit', align: 'right', render: (line) => amount(line.debitCents) },
  { key: 'credit', label: 'Crédit', align: 'right', render: (line) => amount(line.creditCents) },
  { key: 'balance', label: 'Solde', align: 'right', mobile: 'aside', render: (line) => <Money cents={line.balanceCents} strong /> },
]
