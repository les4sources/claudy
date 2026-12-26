import { centsToInput, formatCents, toCents } from '../../utils/money'
import { allocate, vatOf, type InvoiceLine } from '../purchase_invoices/allocation'
import { Button, Card, ChoiceField, MoneyField, SearchableSelect, TextField, type SelectOption } from '../ui'

// Une ligne telle que Rails la lit.
export function toAttributes(line: InvoiceLine) {
  return {
    ...(line.id === null ? {} : { id: line.id }),
    general_account_id: line.accountId,
    team_id: line.teamId,
    label: line.label,
    entered_euros: centsToInput(toCents(line.amount)),
    vat_rate: line.vatRate,
  }
}

// UNE LIGNE d'une facture, d'achat ou de vente : son compte, son pôle, son
// montant et sa TVA.
export function LineCard({
  line,
  title,
  included,
  choices,
  accountLabel = 'Compte',
  error,
  onChange,
  onRemove,
}: {
  line: InvoiceLine
  title: string
  included: boolean
  choices: Record<'accounts' | 'teams' | 'vatRates', SelectOption[]>
  accountLabel?: string
  error: (field: string) => string | undefined
  onChange: (patch: Partial<InvoiceLine>) => void
  onRemove: () => void
}) {
  return (
    <Card title={title}>
      <div className="ui-form">
        <SearchableSelect label={accountLabel} options={choices.accounts} value={line.accountId} placeholder="Chercher un compte…" error={error('account')} onChange={(accountId) => onChange({ accountId })} />
        <div className="ui-form-row">
          <SearchableSelect label="Pôle" clearable options={choices.teams} value={line.teamId} placeholder="Aucun pôle" onChange={(teamId) => onChange({ teamId })} />
          <TextField label="Libellé" value={line.label} onChange={(event) => onChange({ label: event.target.value })} />
        </div>
        <div className="ui-form-row">
          <MoneyField
            label={included ? 'Montant TVA comprise' : 'Montant HTVA'}
            value={line.amount}
            placeholder="0,00"
            error={error('amount')}
            hint={counterpart(line, included)}
            onChange={(event) => onChange({ amount: event.target.value })}
          />
          <ChoiceField label="TVA" options={choices.vatRates} value={line.vatRate} onChange={(vatRate) => onChange({ vatRate })} />
        </div>
        <div className="ui-form-act">
          <Button small variant="ghost" icon="trash" onClick={onRemove} aria-label={`Retirer : ${title}`}>
            Retirer
          </Button>
        </div>
      </div>
    </Card>
  )
}

// Ce que le montant tapé donne de l'autre côté (« 120,55 € HTVA + 7,23 € de
// TVA ») : on vérifie la ligne contre la pièce sans calculer.
function counterpart(line: InvoiceLine, included: boolean): string | undefined {
  const cents = toCents(line.amount)
  const rate = Number(line.vatRate)
  if (!cents || rate === 0) return undefined
  const vat = vatOf(cents, rate, included)
  return included ? `${formatCents(cents - vat)} HTVA + ${formatCents(vat)} de TVA` : `${formatCents(cents + vat)} TVA comprise`
}

// Le reste à ventiler, recalculé pendant qu'on tape. `open` dit pourquoi il
// faut encore ventiler.
export function Totals({ lines, included, total, open }: { lines: InvoiceLine[]; included: boolean; total: string; open: string }) {
  const totalCents = toCents(total) ?? 0
  const { netCents, vatCents, remainingCents } = allocate(lines, included, totalCents)
  const done = remainingCents === 0 && totalCents !== 0
  return (
    <div>
      <ul className="ui-bk-sum">
        <li>
          <span>Ventilé HTVA</span>
          <span>{formatCents(netCents)}</span>
        </li>
        <li>
          <span>TVA</span>
          <span>{formatCents(vatCents)}</span>
        </li>
        <li>
          <span>Reste à ventiler</span>
          <span>{formatCents(remainingCents)}</span>
        </li>
      </ul>
      {totalCents !== 0 && (
        <p className={`ui-bk-rest${done ? ' is-done' : remainingCents < 0 ? ' is-over' : ''}`} role="status">
          {done ? 'La ventilation couvre la facture.' : remainingCents > 0 ? open : 'La ventilation dépasse le total de la facture.'}
        </p>
      )}
    </div>
  )
}
