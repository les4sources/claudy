// LA REVUE DES PROPOSITIONS d'une page de la file : ce que Jev et les règles
// proposent, rangé par lot. Rien n'est affecté tant qu'on n'a pas cliqué. Rendu
// par `Finance::CashEntriesController#propositions`.
import type { Page, VisitOptions } from '@inertiajs/core'
import { Head, router } from '@inertiajs/react'
import { useState, type ReactNode } from 'react'

import { PageGuide, type GuideProps } from '../../../components/finance/PageGuide'
import { EntryLine, useEntryDetail } from '../../../components/finance/queue/EntryLines'
import { SuggestionActions } from '../../../components/finance/queue/SuggestionActions'
import type { DetailedRow, PageOf, Suggestion } from '../../../components/finance/queue/types'
import { ActionButton, Button, Card, Empty, PageHeader, type SelectOption } from '../../../components/ui'
import { formatCents } from '../../../utils/money'
import { keepScroll } from '../../../utils/visits'

type Row = DetailedRow & { suggestion: Suggestion; hint: string | null }
type Bounds = { allocationRuleId: number | null; jevAccountId: number | null; confidence: number }
type Lot = { key: string; title: string; origin: string; totalCents: number; bounds: Bounds | null; rows: Row[] }

export type Props = {
  guide: GuideProps
  filters: string[]
  page: PageOf
  review: { key: string; size: number; proposals: number; lots: Lot[]; without: (DetailedRow & { why: string })[]; askable: boolean; consignors: SelectOption[] }
  decided: number | null
  scope: { name: string; value: string }[]
  urls: { queue: string; propose: string; bulk: string }
}

const count = (n: number) => `${n} ligne${n > 1 ? 's' : ''}`

export default function Propositions(props: Props) {
  const { guide, filters, page, review, urls } = props
  return (
    <>
      <Head title="Propositions" />
      <PageHeader
        dense
        title="Propositions"
        phrase={review.proposals > 0 ? `${count(review.proposals)} sur ${review.size} ont une proposition.` : 'Aucune ligne n’a de proposition assez sûre.'}
        actions={<Button href={urls.queue}>Retour à la file</Button>}
      />
      <div className="ui-stack">
        <PageGuide guide={guide} />
        {(page.count > 1 || filters.length > 0) && (
          <p className="ui-body">
            Les lignes affichées dans la file
            {page.count > 1 && `, page ${page.number}`}
            {filters.length > 0 && `, filtrée sur ${filters.join(', ')}`}.
          </p>
        )}
        <Review key={review.key} {...props} />
      </div>
    </>
  )
}

function Review({ review, page, scope, urls }: Props) {
  // Décidées une à une depuis l'ouverture : elles sortent sans tout recharger.
  const [decided, setDecided] = useState<number[]>([])
  const [showDetail, detail] = useEntryDetail()
  const visit: Omit<VisitOptions, 'method' | 'data'> = {
    only: ['decided'],
    onSuccess: (response: Page) => {
      const id = (response.props as unknown as Props).decided
      if (id) setDecided((before) => [...before, id])
    },
  }
  const lots = review.lots
    .map((lot) => ({ ...lot, rows: lot.rows.filter((row) => !decided.includes(row.suggestion.id)) }))
    .filter((lot) => lot.rows.length > 0)

  if (lots.length === 0 && review.without.length === 0) {
    return (
      <Empty title="Rien à revoir" action={<Button href={urls.queue}>Retour à la file</Button>}>
        Toutes les propositions de cette page sont décidées.
      </Empty>
    )
  }

  // Toujours au moins la page : c'est ce qui ramène à la même revue.
  const revue = { page: String(page.number), ...Object.fromEntries(scope.map(({ name, value }) => [name, value])) }
  return (
    <>
      {lots.map((lot) => (
        <LotCard key={lot.key} lot={lot} consignors={review.consignors} bulkUrl={urls.bulk} revue={revue} visit={visit} onDetail={showDetail} />
      ))}
      {review.without.length > 0 && (
        <Card title="Sans proposition" badge={review.without.length} sub="Elles restent dans la file : rapproche-les ou affecte-les à la main.">
          <div className="ui-bk-entries is-flat">
            {review.without.map((row) => (
              <EntryLine key={row.id} row={row} onOpen={() => showDetail(row)} note={<Dated row={row} />} hint={<span className="ui-hint">{row.why}</span>} />
            ))}
          </div>
          <div className="ui-bk-gestures">
            {review.askable && (
              <ActionButton small href={urls.propose} visit={{ preserveState: false }}>
                Proposer pour ces lignes
              </ActionButton>
            )}
            <Button small variant="ghost" href={urls.queue}>
              Les traiter dans la file
            </Button>
          </div>
        </Card>
      )}
      {detail}
    </>
  )
}

const Dated = ({ row, children }: { row: DetailedRow; children?: ReactNode }) => (
  <span className="ui-hint">
    {row.longDate}
    {children}
  </span>
)

// Un lot a toujours sa borne (une règle, ou un compte proposé par Jev) : il
// n'existe pas de « tout accepter ». Une ligne qui a une autre piste arrive
// décochée : la rapprocher garde le lien avec ce qu'elle paie.
function LotCard({
  lot,
  consignors,
  bulkUrl,
  revue,
  visit,
  onDetail,
}: {
  lot: Lot
  consignors: SelectOption[]
  bulkUrl: string
  revue: Record<string, string>
  visit: Omit<VisitOptions, 'method' | 'data'>
  onDetail: (row: DetailedRow) => void
}) {
  const [unchecked, setUnchecked] = useState(() => lot.rows.filter((row) => row.hint).map((row) => row.suggestion.id))
  const [sending, setSending] = useState(false)
  const chosen = lot.rows.filter((row) => !unchecked.includes(row.suggestion.id))
  const total = (rows: Row[]) => formatCents(rows.reduce((sum, row) => sum + row.suggestion.amountCents, 0))
  const toggle = (id: number) => setUnchecked((before) => (before.includes(id) ? before.filter((other) => other !== id) : [...before, id]))
  const { bounds } = lot

  const accept = () =>
    router.post(
      bulkUrl,
      {
        ...(bounds?.allocationRuleId ? { allocation_rule_id: bounds.allocationRuleId } : { jev_account_id: bounds?.jevAccountId ?? '' }),
        confidence: bounds?.confidence ?? '',
        ids: chosen.map((row) => row.suggestion.id),
        revue,
      },
      { ...keepScroll, onStart: () => setSending(true), onFinish: () => setSending(false) },
    )

  return (
    <Card title={lot.title} badge={lot.rows.length} sub={`${lot.origin} · ${total(lot.rows)}`}>
      {bounds && (
        <div className="ui-bk-inline ui-bk-lot">
          <Button small variant="ghost" onClick={() => setUnchecked(chosen.length === lot.rows.length ? lot.rows.map((row) => row.suggestion.id) : [])}>
            {chosen.length === lot.rows.length ? 'Tout décocher' : 'Tout cocher'}
          </Button>
          <span className="ui-bk-gestures">
            <span className="ui-body">{total(chosen)}</span>
            <Button small variant="primary" loading={sending} disabled={chosen.length === 0} onClick={accept}>
              {chosen.length === 0 ? 'Aucune ligne cochée' : chosen.length === 1 ? 'Accepter la ligne cochée' : `Accepter les ${chosen.length} lignes cochées`}
            </Button>
          </span>
        </div>
      )}
      <div className="ui-bk-entries is-flat">
        {lot.rows.map((row) => (
          <EntryLine
            key={row.id}
            row={row}
            onOpen={() => onDetail(row)}
            lead={
              bounds && (
                <input
                  type="checkbox"
                  className="ui-bk-box"
                  checked={!unchecked.includes(row.suggestion.id)}
                  aria-label={`Inclure ${row.title ?? row.party} dans le lot`}
                  onChange={() => toggle(row.suggestion.id)}
                />
              )
            }
            note={
              <Dated row={row}>
                {' · '}
                {row.suggestion.rationale} ({row.suggestion.source}, {row.suggestion.confidence} % de confiance)
                {row.suggestion.team && ` · pôle ${row.suggestion.team}`}
              </Dated>
            }
            hint={
              row.hint && (
                <span className="ui-bk-hint is-other" title="Rapproche plutôt cette ligne dans la file">
                  Autre piste : {row.hint}
                </span>
              )
            }
            aside={<SuggestionActions suggestion={row.suggestion} consignors={consignors} visit={visit} />}
          />
        ))}
      </div>
    </Card>
  )
}
