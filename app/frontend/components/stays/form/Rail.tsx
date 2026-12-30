// Les notes, combien ça coûte, et est-ce que j'enregistre : le devis suit la composition
// et reste sous les yeux (Michael, 2026-07-27).
import type { ReactNode } from 'react'

import { centsToInput, formatCents } from '../../../utils/money'
import { CheckboxField, ChoiceField, MoneyField } from '../../ui'
import { Block } from './Block'
import type { Live, Part } from './types'

export function Rail({ values, set, errors, options, live, stale, creating, notes, children }: Part & { live: Live; stale: boolean; creating: boolean; notes: ReactNode; children: ReactNode }) {
  const { quote } = live
  const deposit = quote && quote.depositCents > 0 ? centsToInput(quote.depositCents) : ''
  return (
    <aside className="ui-sf-rail">
      {notes}
      <Block title="Devis">
        <div className="ui-form">
          <div className="ui-sf-quote" aria-live="polite" aria-busy={stale}>
            <p>
              Total calculé <b>{quote ? formatCents(quote.totalCents) : '—'}</b>
            </p>
            {quote && quote.lines.length > 0 ? (
              <ul>
                {quote.lines.map((line, index) => (
                  <li key={index}>
                    <span>{line.label}</span>
                    <span>{formatCents(line.amountCents)}</span>
                  </li>
                ))}
              </ul>
            ) : (
              <p className="ui-hint">Rien à facturer pour l’instant : compose le séjour, le devis suit.</p>
            )}
          </div>
          <MoneyField
            label="Montant demandé"
            hint="Laisse vide pour appliquer le devis. Un montant remplace le total."
            value={values.priceOverride}
            error={errors.priceOverride}
            onChange={({ target }) => set({ priceOverride: target.value })}
          />
          <ChoiceField
            label="Facture"
            hint="« À fournir » place le séjour dans Facturation."
            options={options.invoices}
            value={values.invoiceStatus}
            onChange={(invoiceStatus) => set({ invoiceStatus })}
          />
          {creating && (
            <>
              <CheckboxField label="Créer un paiement en attente" checked={values.initialPayment} onChange={({ target }) => set({ initialPayment: target.checked })} />
              {values.initialPayment && (
                <MoneyField
                  label="Montant du paiement"
                  hint="Proposé : l’acompte du devis."
                  value={values.initialAmount ?? deposit}
                  error={errors.initialAmount}
                  onChange={({ target }) => set({ initialAmount: target.value })}
                />
              )}
            </>
          )}
        </div>
      </Block>
      {children}
    </aside>
  )
}
