// LA FILE « À AFFECTER » : les mouvements d'argent qu'il reste à expliquer, et
// rien d'autre. On la vide sans quitter l'endroit où l'on est. Rendu par
// `Finance::CashEntriesController#unallocated`.
import type { Page, VisitOptions } from '@inertiajs/core'
import { Head, router } from '@inertiajs/react'
import { useState } from 'react'

import { FilterForm } from '../../../components/finance/FilterForm'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { DayGroup, useEntryDetail } from '../../../components/finance/queue/EntryLines'
import { QueueEntry } from '../../../components/finance/queue/QueueEntry'
import type { AllocationChoices, Day, PageOf, QueueLine } from '../../../components/finance/queue/types'
import {
  ActionButton,
  ActiveFilters,
  Button,
  DateField,
  Empty,
  MoneyField,
  PageHeader,
  Pagination,
  SearchableSelect,
  TextField,
  type ActiveFilter,
  type SelectOption,
} from '../../../components/ui'

type Touched = { id: number; error: string | null; line: QueueLine | null }

type Filter = {
  q: string
  cashAccountId: string
  sens: string
  from: string
  to: string
  min: string
  max: string
  accounts: SelectOption[]
  directions: SelectOption[]
  chips: ActiveFilter[]
}

type List = { key: string; days: Day<QueueLine>[]; choices: AllocationChoices; flows: SelectOption[] }

export type Props = {
  guide: GuideProps
  counts: { pending: number; filtered: number }
  filter: Filter
  page: PageOf
  list: List
  touched: Touched | null
  urls: { queue: string; rules: string; journal: string; propose: string }
}

const lines = (count: number) => `${count} ligne${count > 1 ? 's' : ''}`

export default function Unallocated({ guide, counts, filter, page, list, urls }: Props) {
  const filtered = filter.chips.length > 0
  return (
    <>
      <Head title="À affecter" />
      <PageHeader
        dense
        title="À affecter"
        phrase={counts.pending === 0 ? 'Rien n’attend.' : `${lines(counts.pending)} en attente. Une ligne entièrement affectée se comptabilise toute seule.`}
        actions={
          <>
            <Button variant="ghost" href={urls.rules}>
              Règles d’affectation
            </Button>
            <Button variant="ghost" href={urls.journal}>
              Tout le journal
            </Button>
          </>
        }
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <Filters key={JSON.stringify(filter.chips)} filter={filter} />
        <ActiveFilters
          filters={filter.chips}
          clearHref={urls.queue}
          count={filtered ? `${lines(counts.filtered)} sur ${counts.pending} en attente` : undefined}
        />
        {list.days.length === 0 ? (
          <Nothing filtered={filtered} counts={counts} page={page} queueUrl={urls.queue} />
        ) : (
          <>
            <div className="ui-bk-inline">
              {/* L'invitation ne se montre QUE quand la pile est haute : à cinq
                  lignes, écrire une règle coûte plus cher que les classer. */}
              <p className="ui-body ui-bk-grow">
                {counts.pending >= 20 && (
                  <>
                    Beaucoup de lignes se ressemblent d’un mois à l’autre : <a href={urls.rules}>écrire une règle d’affectation</a> évite de reclasser la même
                    dépense à chaque fois.
                  </>
                )}
              </p>
              <ActionButton variant="primary" href={urls.propose} visit={{ preserveScroll: false, preserveState: false }}>
                Proposer pour toutes les lignes affichées
              </ActionButton>
            </div>
            <Lines key={list.key} list={list} />
            <Pagination page={page.number} pages={page.count} total={page.total} perPage={page.perPage} hrefFor={(number) => page.baseUrl + number} />
          </>
        )}
      </div>
    </>
  )
}

function Filters({ filter }: { filter: Filter }) {
  const { q, cashAccountId, sens, from, to, min, max } = filter
  return (
    <FilterForm label="Filtrer la file" values={{ q, cash_account_id: cashAccountId, sens, from, to, min, max }}>
      {(draft, set) => (
        <>
          <TextField label="Rechercher" type="search" placeholder="Nom, communication…" autoComplete="off" value={draft.q} onChange={(event) => set('q')(event.target.value)} />
          <SearchableSelect label="Compte" clearable options={filter.accounts} value={draft.cash_account_id} placeholder="Tous" onChange={set('cash_account_id')} />
          <SearchableSelect label="Sens" clearable options={filter.directions} value={draft.sens} placeholder="Tous" onChange={set('sens')} />
          <DateField label="Du" value={draft.from} onChange={(event) => set('from')(event.target.value)} />
          <DateField label="Au" value={draft.to} onChange={(event) => set('to')(event.target.value)} />
          <MoneyField label="Montant minimum" placeholder="0,00" value={draft.min} onChange={(event) => set('min')(event.target.value)} />
          <MoneyField label="Montant maximum" placeholder="Sans limite" value={draft.max} onChange={(event) => set('max')(event.target.value)} />
        </>
      )}
    </FilterForm>
  )
}

function Nothing({ filtered, counts, page, queueUrl }: { filtered: boolean; counts: Props['counts']; page: PageOf; queueUrl: string }) {
  // Une page au-delà de la dernière : la file a fondu entre-temps.
  if (counts.filtered > 0) return <PageDone onNext={() => router.visit(`${page.baseUrl}1`)} />
  if (filtered && counts.pending > 0) {
    return (
      <Empty title="Aucune ligne en attente ne correspond à ces filtres" action={<Button href={queueUrl}>Retirer les filtres</Button>}>
        La file en compte {counts.pending} en tout.
      </Empty>
    )
  }
  return (
    <Empty title="Rien à affecter">
      Tout ce qui est passé en trésorerie est ventilé et comptabilisé. C’est l’état dans lequel on veut finir chaque mois.
    </Empty>
  )
}

const PageDone = ({ onNext }: { onNext: () => void }) => (
  <Empty
    title="Page traitée"
    action={
      <Button variant="primary" onClick={onNext}>
        Afficher les lignes suivantes
      </Button>
    }
  >
    Les lignes suivantes de la file ont glissé sur cette page.
  </Empty>
)

// Ce qu'un geste a fait d'une ligne depuis que la liste est chargée : sortie de
// la file, ou redessinée (`version` remet son formulaire à neuf).
type Change = { line: QueueLine | null; error: string | null; version: number }

function Lines({ list }: { list: List }) {
  const [changes, setChanges] = useState<Record<number, Change>>({})
  const [showDetail, detail] = useEntryDetail()

  // Après un geste, Rails ne rend que la ligne touchée et les compteurs : ni la
  // page ni les autres lignes ouvertes ne bougent.
  const visit: Omit<VisitOptions, 'method' | 'data'> = {
    only: ['touched', 'counts'],
    onSuccess: (response: Page) => {
      const touched = (response.props as unknown as Props).touched
      if (!touched) return
      setChanges((before) => {
        const version = before[touched.id]?.version ?? 0
        // Refusée, elle garde ce qu'on a tapé.
        return { ...before, [touched.id]: { line: touched.line, error: touched.error, version: touched.error ? version : version + 1 } }
      })
    },
  }

  const days = list.days
    .map((day) => ({ ...day, lines: day.lines.map((line) => changes[line.id]?.line ?? line).filter((line) => changes[line.id]?.line !== null) }))
    .filter((day) => day.lines.length > 0)

  if (days.length === 0) return <PageDone onNext={() => router.reload()} />

  return (
    <div>
      {days.map((day) => (
        <DayGroup key={day.date} day={day}>
          {day.lines.map((line) => {
            const change = changes[line.id]
            return (
              <QueueEntry
                key={`${line.id}-${change?.version ?? 0}`}
                line={line}
                choices={list.choices}
                flows={list.flows}
                error={change?.error ?? null}
                startOpen={change !== undefined}
                visit={visit}
                onDetail={showDetail}
              />
            )
          })}
        </DayGroup>
      ))}
      {detail}
    </div>
  )
}
