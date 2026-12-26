import { formatCents } from '../../utils/money'
import { Badge, Code, CopyButton, Money, Status, type BadgeTone } from '../ui'

export type Payable = {
  key: string
  beneficiary: string
  label: string
  url: string | null
  entity: string | null
  due: string | null
  daysLate: number
  amountCents: number
  remainingCents: number
  allocatedCents: number | null
  iban: string | null
  communication: string | null
  // Pourquoi elle ne peut pas entrer dans le fichier SEPA (null = elle peut).
  problem: string | null
  notes: { tone: BadgeTone; label: string; title?: string; url?: string }[]
}

// Une dette à payer. L'IBAN et la communication se COPIENT : une faute de
// frappe sur un IBAN envoie l'argent ailleurs.
export function PayableLine({ row, picked, onPick }: { row: Payable; picked: boolean; onPick?: () => void }) {
  return (
    <article className="ui-bk-entry ui-bk-due">
      {onPick && (
        <input
          type="checkbox"
          className="ui-bk-box"
          checked={picked && !row.problem}
          disabled={row.problem !== null}
          title={row.problem ?? undefined}
          aria-label={`Mettre ${row.beneficiary} dans le fichier SEPA`}
          onChange={onPick}
        />
      )}
      <div className="ui-bk-entry-m">
        <div className="ui-bk-tags">
          <a className="ui-bk-entry-t" href={row.url ?? undefined}>
            {row.beneficiary}
          </a>
          {row.entity && <Badge>{row.entity}</Badge>}
          {row.daysLate > 0 && <Status kind="no" label={`En retard de ${row.daysLate} j`} />}
          {row.allocatedCents !== null && <Status kind="pre" label={`Déjà rapproché : ${formatCents(row.allocatedCents)}`} />}
          {!row.iban && <Status kind="todo" label="Sans IBAN" />}
          {row.notes.map((note) =>
            note.url ? (
              <a key={note.label} href={note.url} title={note.title}>
                <Badge tone={note.tone}>{note.label}</Badge>
              </a>
            ) : (
              <Badge key={note.label} tone={note.tone}>
                {note.label}
              </Badge>
            ),
          )}
        </div>
        <span className="ui-bk-entry-p">
          {row.label} · {row.due ? `échéance le ${row.due}` : 'sans échéance'}
        </span>
        {(row.iban || row.communication) && (
          <div className="ui-bk-copy">
            {row.iban && (
              <span>
                <Code>{row.iban}</Code>
                <CopyButton text={row.iban} label="Copier l’IBAN" />
              </span>
            )}
            {row.communication && (
              <span>
                <Code>{row.communication}</Code>
                <CopyButton text={row.communication} label="Copier la communication" />
              </span>
            )}
          </div>
        )}
        {onPick && row.problem && <span className="ui-hint">Pas dans le fichier SEPA : {row.problem}</span>}
      </div>
      <div className="ui-bk-entry-a">
        <Money cents={row.amountCents} strong />
        {row.allocatedCents !== null && <small>reste {formatCents(row.remainingCents)}</small>}
      </div>
    </article>
  )
}
