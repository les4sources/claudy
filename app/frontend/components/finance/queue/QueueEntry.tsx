import type { VisitOptions } from '@inertiajs/core'
import { useEffect, useId, useState } from 'react'

import { formatCents } from '../../../utils/money'
import { Button, Notice, Skeleton, type SelectOption } from '../../ui'
import { AllocationForm } from './AllocationForm'
import { AllocationList, EntryLine } from './EntryLines'
import { LeadCard } from './LeadCard'
import { StayChoice } from './StayChoice'
import { SuggestionActions } from './SuggestionActions'
import type { AllocationChoices, DetailedRow, QueueLine, StayChoices, Suggestion } from './types'

type Props = {
  line: QueueLine
  choices: AllocationChoices
  flows: SelectOption[]
  // Le refus du dernier geste : il s'écrit DANS la ligne, un message en haut de
  // page est hors de vue quand on travaille en bas.
  error: string | null
  startOpen?: boolean
  visit: Omit<VisitOptions, 'method' | 'data'>
  onDetail: (row: DetailedRow) => void
}

// Une ligne de la file « À affecter » : son en-tête, et tout ce qui engage
// (pistes, proposition, formulaire) derrière « Affecter ». Déroulé pour toute
// la page, ça enterrerait la communication, qui est ce qu'on vient lire.
export function QueueEntry({ line, choices, flows, error, startOpen = false, visit, onDetail }: Props) {
  const [open, setOpen] = useState(startOpen)
  // Une fois ouverte, la ligne garde ce qu'on y a tapé, même repliée.
  const [opened, setOpened] = useState(startOpen)
  const panel = useId()
  const toggle = () => {
    setOpen((before) => !before)
    setOpened(true)
  }

  return (
    <article className={`ui-bk-qline${open ? ' is-open' : ''}`}>
      <EntryLine
        row={line}
        onOpen={() => onDetail(line)}
        hint={line.hint && <span className="ui-bk-hint">{line.hint}</span>}
        aside={
          <Button small variant={open ? 'secondary' : 'primary'} aria-expanded={open} aria-controls={panel} onClick={toggle}>
            {line.started ? 'Compléter' : 'Affecter'}
          </Button>
        }
      />
      {opened && (
        <div className="ui-bk-panel" id={panel} hidden={!open}>
          {error && <Notice tone="no">{error}</Notice>}
          {line.leads.map((lead) => (
            <LeadCard key={lead.key} lead={lead} flows={flows} visit={visit} />
          ))}
          <SuggestionCard line={line} choices={choices} visit={visit} />
          {line.staysUrl && <LazyStays url={line.staysUrl} visit={visit} />}
          {line.detail.allocations.length > 0 && (
            <div>
              <h3 className="ui-h3">Déjà affecté</h3>
              <AllocationList allocations={line.detail.allocations} />
            </div>
          )}
          <AllocationForm line={line.form} remainingCents={line.remainingCents} choices={choices} fromQueue visit={visit} onCancel={toggle} />
        </div>
      )}
    </article>
  )
}

// La proposition d'une règle est déjà là ; celle de Jev se demande à
// l'ouverture de la ligne.
function SuggestionCard({ line, choices, visit }: Pick<Props, 'line' | 'choices' | 'visit'>) {
  const asked = useJson<{ suggestion: Suggestion | null }>(line.suggestionUrl)
  const suggestion = line.suggestion ?? asked.data?.suggestion
  if (!suggestion) return asked.loading ? <p className="ui-hint">Jev cherche une proposition…</p> : null
  return (
    <div className="ui-bk-lead is-suggestion">
      <div className="ui-bk-grow">
        <p className="ui-body">
          <strong>Proposition :</strong> {[suggestion.account, suggestion.team, formatCents(suggestion.amountCents)].filter(Boolean).join(' · ')}
        </p>
        <p className="ui-hint">
          {suggestion.rationale} ({suggestion.source}, {suggestion.confidence} % de confiance)
        </p>
      </div>
      <SuggestionActions suggestion={suggestion} consignors={choices.consignors} visit={visit} />
    </div>
  )
}

function LazyStays({ url, visit }: { url: string; visit: Props['visit'] }) {
  const { data, loading } = useJson<{ stays: StayChoices | null }>(url)
  if (loading) return <Skeleton lines={2} label="Chargement des séjours…" />
  return data?.stays ? <StayChoice stays={data.stays} visit={visit} /> : null
}

// Un complément de la ligne, demandé quand elle s'ouvre. S'il n'arrive pas, la
// ligne se travaille sans lui.
function useJson<T>(url: string | null): { data: T | null; loading: boolean } {
  const [data, setData] = useState<T | null>(null)
  const [loading, setLoading] = useState(url !== null)
  useEffect(() => {
    if (!url) return setLoading(false)
    const abort = new AbortController()
    fetch(url, { headers: { Accept: 'application/json' }, signal: abort.signal })
      .then((response) => (response.ok ? (response.json() as Promise<T>) : null))
      .then(setData)
      .catch(() => undefined)
      .finally(() => !abort.signal.aborted && setLoading(false))
    return () => abort.abort()
  }, [url])
  return { data, loading }
}
