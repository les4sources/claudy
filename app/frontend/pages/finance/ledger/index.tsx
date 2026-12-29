// LE GRAND LIVRE : toutes les lignes d'un compte, dans l'ordre, avec le solde qui
// court. Rendu par `Finance::LedgerController#index`.
import { Head } from '@inertiajs/react'

import { EntityFilter, ExportButtons, ExportNote, PeriodForm, type BooksScope } from '../../../components/finance/Books'
import type { Entry } from '../../../components/finance/EntryDetails'
import { LedgerLines } from '../../../components/finance/ledger/LedgerLines'
import type { LedgerAccount, Refusal } from '../../../components/finance/ledger/types'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { Empty, PageHeader, SearchableSelect, type SelectOption } from '../../../components/ui'

export type Props = BooksScope & {
  guide: GuideProps
  filter: { accountId: string; thirdPartyId: string }
  accounts: SelectOption[]
  // Les comptes où une ligne peut être déplacée.
  targets: SelectOption[]
  thirdParties: SelectOption[]
  account: LedgerAccount | null
  // Chargées à l'ouverture d'une fenêtre.
  entry?: Entry | null
  refusal?: Refusal | null
}

export default function Index({ guide, filter, accounts, targets, thirdParties, account, entry, refusal, ...scope }: Props) {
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
        ) : (
          <LedgerLines
            // Un autre compte, une autre période : les lignes déplacées s'oublient.
            key={[account.id, filter.thirdPartyId, scope.period.from, scope.period.to, scope.export.entityName].join('|')}
            account={account}
            period={scope.period}
            targets={targets}
            entry={entry}
            refusal={refusal}
          />
        )}
      </div>
    </>
  )
}
