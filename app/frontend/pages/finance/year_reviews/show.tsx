// LA REVUE DE L'ANNÉE : tout ce qui a été affecté, compte par compte, et ce qui
// ne l'est pas encore ; un mauvais compte se corrige sur sa ligne. Rendu par
// `Finance::YearReviewsController#show`.
import { Head } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'

import type { Entry } from '../../../components/finance/EntryDetails'
import { EntryDialog } from '../../../components/finance/ledger/EntryDialog'
import type { Refusal } from '../../../components/finance/ledger/types'
import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { AccountSection } from '../../../components/finance/review/AccountSection'
import { PendingLines } from '../../../components/finance/review/PendingLines'
import { nextToRead, withEmptied, type PendingLine, type ReviewAccount, type ReviewLine } from '../../../components/finance/review/types'
import { Button, Empty, FilterBar, Notice, PageHeader, ProgressBar, SearchFilter, Segmented, type Segment, type SelectOption } from '../../../components/ui'

type Review = {
  year: { id: number; label: string; entity: string; closed: boolean }
  query: string
  progress: { done: number; total: number }
  families: Segment[]
  states: Segment[]
  accounts: ReviewAccount[]
  pending: PendingLine[]
  excluded: { count: number; url: string }
  clearUrl: string
}

export type Props = {
  guide: GuideProps
  entities: Segment[]
  years: Segment[]
  targets: SelectOption[]
  review: Review | null
  // Chargées à la demande.
  entry?: Entry | null
  refusal?: Refusal | null
}

export default function Show({ guide, entities, years, targets, review, entry, refusal }: Props) {
  return (
    <>
      <Head title="Revue de l’année" />
      <PageHeader
        dense
        title="Revue de l’année"
        phrase={review ? `${review.year.entity}, exercice ${review.year.label}. Les comptes de banque et de caisse n’y sont pas : leurs lignes viennent des relevés.` : undefined}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        <div className="ui-bk-tags">
          <Segmented label="Structure" items={entities} />
          {years.length > 1 && <Segmented label="Exercice" items={years} />}
        </div>
        {review ? (
          // Une autre année, une autre recherche : on repart d'une page neuve.
          <Accounts key={`${review.year.id}|${review.query}`} review={review} targets={targets} entry={entry} refusal={refusal} />
        ) : (
          <Empty title="Aucun exercice pour cette structure">Il se crée dans Clôture › Exercices.</Empty>
        )}
      </div>
    </>
  )
}

function Accounts({ review, targets, entry, refusal }: { review: Review; targets: SelectOption[] } & Pick<Props, 'entry' | 'refusal'>) {
  const searching = review.query !== ''
  const [open, setOpen] = useState<Set<number>>(() => new Set(searching ? review.accounts.map(({ id }) => id) : []))
  const [reading, setReading] = useState<{ line: ReviewLine; entryId: number } | null>(null)
  const known = useRef(new Map<number, ReviewAccount>())
  useEffect(() => review.accounts.forEach((account) => known.current.set(account.id, account)), [review.accounts])

  const accounts = withEmptied(review.accounts, known.current, open)
  const allOpen = accounts.length > 0 && accounts.every(({ id }) => open.has(id))
  const toggle = (id: number) => setOpen((before) => (before.has(id) ? new Set([...before].filter((one) => one !== id)) : new Set([...before, id])))

  // Le compte jugé bon se ferme, le suivant s'ouvre à sa place.
  const goOn = (current: ReviewAccount) => {
    const next = nextToRead(review.accounts, current)
    setOpen((before) => new Set([...[...before].filter((id) => id !== current.id), ...(next ? [next.id] : [])]))
    if (next) requestAnimationFrame(() => document.getElementById(`revue-${next.id}`)?.scrollIntoView?.({ block: 'start' }))
  }

  const { done, total } = review.progress
  return (
    <>
      {review.year.closed && <Notice tone="info">L’exercice {review.year.label} est clôturé : il se relit, plus rien ne s’y change.</Notice>}
      {!searching && total > 0 && <ProgressBar value={done} max={total} label="Comptes relus" text={`${done} compte${done > 1 ? 's' : ''} relu${done > 1 ? 's' : ''} sur ${total}`} />}
      <FilterBar label="Chercher et filtrer">
        <SearchFilter value={review.query} label="Chercher dans l’année" placeholder="Nom, libellé, compte ou montant…" />
        <Segmented label="Famille de comptes" items={review.families} />
        <Segmented label="Avancement" items={review.states} />
      </FilterBar>
      {review.pending.length > 0 && <PendingLines lines={review.pending} targets={targets} />}
      {accounts.length === 0 ? (
        searching ? (
          <Empty title={`Rien pour « ${review.query} »`} action={<Button href={review.clearUrl}>Effacer la recherche</Button>}>
            Ni ligne affectée, ni ligne à affecter dans cet exercice.
          </Empty>
        ) : (
          <Empty title={done > 0 && done === total ? 'Tous ces comptes sont relus' : 'Aucune écriture à relire'}>Une ligne qui arrive sur un compte relu le ramène ici.</Empty>
        )
      ) : (
        <>
          <div className="ui-bk-inline">
            <p className="ui-hint ui-bk-grow">
              {accounts.length} compte{accounts.length > 1 ? 's' : ''}, {accounts.reduce((sum, account) => sum + account.count, 0)} lignes
              {review.excluded.count > 0 && (
                <>
                  . Hors comptes : <a href={review.excluded.url}>{review.excluded.count} mouvement{review.excluded.count > 1 ? 's' : ''} exclu{review.excluded.count > 1 ? 's' : ''}</a>, avec leur motif
                </>
              )}
            </p>
            <Button small variant="ghost" onClick={() => setOpen(new Set(allOpen ? [] : accounts.map(({ id }) => id)))}>
              {allOpen ? 'Tout fermer' : 'Tout ouvrir'}
            </Button>
          </div>
          <div className="ui-bk-revs">
            {accounts.map((account) => (
              <AccountSection
                key={account.id}
                account={account}
                open={open.has(account.id)}
                searching={searching}
                targets={targets}
                refusal={refusal}
                onToggle={() => toggle(account.id)}
                onApproved={() => goOn(account)}
                onReadEntry={(line) => setReading({ line, entryId: line.entryId })}
              />
            ))}
          </div>
        </>
      )}
      {reading && <EntryDialog line={reading.line} entryId={reading.entryId} entry={entry} onOpen={(entryId) => setReading({ line: reading.line, entryId })} onClose={() => setReading(null)} />}
    </>
  )
}
