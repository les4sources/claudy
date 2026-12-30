import { useState, type ReactNode } from 'react'

import triodos from '../../../images/triodos-symbol.png'
import { formatCents } from '../../../utils/money'
import { Button, Dialog, Facts, Icon, Money, type IconName } from '../../ui'
import type { Allocation, Day, DetailedRow, EntryRow } from './types'

// Une journée : la date UNE fois, en pastille calendrier, et tous ses
// mouvements à droite (Michael, 2026-09-20). L'année ne s'affiche que hors de
// l'année en cours ; la date complète est toujours au survol.
export function DayGroup<T>({ day, children }: { day: Omit<Day<T>, 'lines'>; children: ReactNode }) {
  return (
    <section className="ui-bk-day" aria-label={day.title}>
      <time className="ui-bk-date" dateTime={day.date} title={day.title}>
        <strong>{day.day}</strong>
        <span>{day.month}</span>
        {day.year && <span>{day.year}</span>}
        <small>{day.weekday}</small>
      </time>
      <div className="ui-bk-entries">{children}</div>
    </section>
  )
}

const SOURCES: Record<EntryRow['source']['kind'], IconName> = { bank: 'swap', cash: 'wallet', stripe: 'receipt' }

function Source({ source }: { source: EntryRow['source'] }) {
  if (source.triodos) return <img className="ui-bk-source" src={triodos} alt={source.title} title={source.title} />
  return (
    <span className="ui-bk-source" role="img" aria-label={source.title} title={source.title}>
      <Icon name={SOURCES[source.kind]} size={15} />
    </span>
  )
}

// La ligne telle qu'on la SCANNE : la communication d'abord (c'est ce qu'on lit
// en premier), le tiers dessous, l'indice, le montant. `onOpen` : le titre ouvre
// le détail sans quitter la liste ; sinon il mène à la fiche.
export function EntryLine({ row, hint, lead, note, aside, onOpen }: { row: EntryRow; hint?: ReactNode; lead?: ReactNode; note?: ReactNode; aside?: ReactNode; onOpen?: () => void }) {
  const title = row.title ?? 'Sans communication'
  const className = `ui-bk-entry-t${row.title ? '' : ' is-empty'}`
  return (
    <div className="ui-bk-entry">
      {lead}
      <Source source={row.source} />
      <div className="ui-bk-entry-m">
        {onOpen ? (
          <button type="button" className={className} title="Voir le détail de la ligne" onClick={onOpen}>
            {title}
          </button>
        ) : row.url ? (
          <a className={className} href={row.url}>
            {title}
          </a>
        ) : (
          <span className={className}>{title}</span>
        )}
        <span className="ui-bk-entry-p">{row.party}</span>
        {note}
      </div>
      {row.comments && (
        <a className="ui-bk-talk" href={row.comments.url} aria-label={`${row.comments.count} commentaire${row.comments.count > 1 ? 's' : ''}`}>
          <Icon name="chat" size={14} />
          {row.comments.count}
        </a>
      )}
      {hint}
      <span className="ui-bk-entry-a">
        <Money cents={row.amountCents} signed strong />
        {row.started && row.remainingCents !== 0 && <small>reste {formatCents(row.remainingCents)}</small>}
      </span>
      {aside && <span className="ui-bk-entry-g">{aside}</span>}
    </div>
  )
}

export function AllocationList({ allocations }: { allocations: Allocation[] }) {
  return (
    <ul className="ui-bk-allocs">
      {allocations.map((allocation) => (
        <li key={allocation.id}>
          <span>
            {allocation.account}
            <small className="ui-xp-sub">
              {allocation.team ?? 'Pôle non affecté'} · {allocation.entity}
            </small>
          </span>
          <Money cents={allocation.amountCents} />
        </li>
      ))}
    </ul>
  )
}

// Tout ce que la banque dit de la ligne, sans quitter la file. La fenêtre
// montre, elle ne classe pas.
export function EntryDetailDialog({ row, onClose }: { row: DetailedRow; onClose: () => void }) {
  const { detail } = row
  return (
    <Dialog
      open
      onClose={onClose}
      title={detail.heading}
      over={`${row.longDate} · ${detail.account}`}
      footer={
        row.url && (
          <Button small href={row.url}>
            Ouvrir la page de la ligne
          </Button>
        )
      }
    >
      <div className="ui-stack">
        <Facts
          missing="Rien"
          items={[
            { label: 'Montant', value: <Money cents={row.amountCents} signed strong /> },
            { label: 'Contrepartie', value: detail.counterparty },
            { label: 'IBAN de la contrepartie', value: detail.iban },
            { label: 'Date de valeur', value: detail.valueDate },
            { label: 'Code opération', value: detail.transactionCode },
            { label: 'Référence du relevé', value: detail.statementRef },
            { label: 'Statut', value: row.status.label },
            // Entière, retours à la ligne compris : c'est souvent la fin,
            // coupée dans la file, qui dit à quoi sert le virement.
            { label: 'Communication', value: detail.communication && <span className="ui-bk-pre">{detail.communication}</span> },
            ...(detail.label ? [{ label: 'Libellé', value: detail.label }] : []),
            { label: 'Reste à affecter', value: <Money cents={row.remainingCents} strong /> },
          ]}
        />
        <div>
          <h3 className="ui-h3">Affectations</h3>
          {detail.allocations.length === 0 ? <p className="ui-empty">Rien d’affecté pour l’instant.</p> : <AllocationList allocations={detail.allocations} />}
        </div>
      </div>
    </Dialog>
  )
}

// La fenêtre de détail d'une liste : `[open, dialog]`.
export function useEntryDetail(): [(row: DetailedRow) => void, ReactNode] {
  const [row, setRow] = useState<DetailedRow | null>(null)
  return [setRow, row && <EntryDetailDialog row={row} onClose={() => setRow(null)} />]
}
