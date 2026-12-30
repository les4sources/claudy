// LE JOURNAL DE TRÉSORERIE : tous les mouvements d'argent réels, un par ligne.
// Il se lit, il ne se travaille pas : ce qui reste à faire est dans « À
// affecter ». Rendu par `Finance::CashEntriesController#index`.
import { Head } from '@inertiajs/react'

import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { DayGroup, EntryLine } from '../../../components/finance/queue/EntryLines'
import type { Day, EntryRow, PageOf } from '../../../components/finance/queue/types'
import { Button, DateField, Empty, MoneyField, Notice, PageHeader, Pagination, SearchableSelect, Status, TextField, type SelectOption } from '../../../components/ui'
import { formatCents } from '../../../utils/money'

export type Props = {
  guide: GuideProps
  filter: { q: string; amount: string; cashAccountId: string; status: string; from: string; to: string; accounts: SelectOption[]; statuses: SelectOption[] }
  unreadableAmount: boolean
  searched: string
  pending: { count: number; cents: number }
  days: Day<EntryRow>[]
  page: PageOf
  urls: { index: string; unallocated: string | null; new: string | null; clearSearch: string }
}

export default function Index({ guide, filter, unreadableAmount, searched, pending, days, page, urls }: Props) {
  return (
    <>
      <Head title="Trésorerie" />
      <PageHeader
        dense
        title="Trésorerie"
        phrase={
          pending.count === 0
            ? 'Tout est affecté.'
            : `${pending.count} ligne${pending.count > 1 ? 's' : ''} à affecter, pour ${formatCents(pending.cents)}.`
        }
        actions={
          <>
            {urls.new && <Button href={urls.new}>Nouvelle ligne</Button>}
            {pending.count > 0 && urls.unallocated && (
              <Button variant="primary" href={urls.unallocated}>
                À affecter
              </Button>
            )}
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Filters key={page.baseUrl} filter={filter} />
        {unreadableAmount && (
          <Notice tone="todo">
            « {filter.amount} » n’est pas un montant : la recherche l’ignore. Écris par exemple « 45,90 ».
          </Notice>
        )}
        {days.length === 0 ? (
          searched ? (
            <Empty title={`Aucune ligne ne correspond à ${searched} sur cette période`} action={<Button href={urls.clearSearch}>Effacer la recherche</Button>}>
              Élargis les dates, ou cherche un autre mot de la communication.
            </Empty>
          ) : (
            <Empty title="Aucune ligne de trésorerie sur cette période">{urls.new ? 'Importe un relevé bancaire, ou élargis les dates.' : 'Élargis les dates pour en voir plus.'}</Empty>
          )
        ) : (
          <>
            <p className="ui-body">
              {page.total} ligne{page.total > 1 && 's'}
              {searched && ` pour ${searched}`}
            </p>
            <div>
              {days.map((day) => (
                <DayGroup key={day.date} day={day}>
                  {day.lines.map((row) => (
                    <EntryLine key={row.id} row={row} aside={<Status {...row.status} />} />
                  ))}
                </DayGroup>
              ))}
            </div>
            <Pagination page={page.number} pages={page.count} total={page.total} perPage={page.perPage} hrefFor={(number) => page.baseUrl + number} />
          </>
        )}
      </div>
    </>
  )
}

function Filters({ filter }: { filter: Props['filter'] }) {
  const { q, amount, cashAccountId, status, from, to } = filter
  return (
    <FilterForm label="Chercher dans le journal" submitLabel="Afficher" values={{ q, amount, cash_account_id: cashAccountId, status, from, to }}>
      {(draft, set) => (
        <>
          <TextField label="Rechercher" type="search" placeholder="Nom, communication…" autoComplete="off" value={draft.q} onChange={(event) => set('q')(event.target.value)} />
          <MoneyField label="Montant" placeholder="0,00" value={draft.amount} onChange={(event) => set('amount')(event.target.value)} />
          <SearchableSelect label="Compte" clearable options={filter.accounts} value={draft.cash_account_id} placeholder="Tous" onChange={set('cash_account_id')} />
          <SearchableSelect label="Statut" clearable options={filter.statuses} value={draft.status} placeholder="Tous" onChange={set('status')} />
          <DateField label="Du" value={draft.from} onChange={(event) => set('from')(event.target.value)} />
          <DateField label="Au" value={draft.to} onChange={(event) => set('to')(event.target.value)} />
        </>
      )}
    </FilterForm>
  )
}
