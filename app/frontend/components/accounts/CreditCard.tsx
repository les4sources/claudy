import { formatCents } from '../../utils/money'
import { Money } from '../ui'
import type { Account, Credit } from './types'

// CE QUI EST EN SA FAVEUR, et d'où ça vient (Michael, 2026-12-29 : « on ne
// comprend pas d'où ça vient ») : les versements que rien n'a encore consommés,
// moins ce qui reste à régler. Le compte tombe juste sous les yeux.
export function CreditCard({ account, credits, dueCents }: { account: Account; credits: Credit[]; dueCents: number }) {
  return (
    <section className="ui-card ui-ma-card is-credit" aria-labelledby="en-sa-faveur">
      <header className="ui-ma-h">
        <div>
          <h2 id="en-sa-faveur">En sa faveur</h2>
          <p>
            {account.kind === 'human'
              ? `Les 4 Sources doit cette somme à ${account.name} : elle se règle par virement.`
              : 'Versé, mais pas encore facturé : les charges du mois se posent en fin de mois et s’en déduiront.'}
          </p>
        </div>
        <span className="ui-ma-total">
          <Money cents={-account.balanceCents} strong />
        </span>
      </header>
      <div className="ui-ma-credits">
        {credits.map((credit) => (
          <section key={credit.label}>
            <h3>
              {credit.label}
              <Money cents={credit.amountCents} strong />
            </h3>
            <ul>
              {credit.lines.map((line) => (
                <li key={line.key}>
                  <span>
                    {line.communication ?? line.label}
                    {line.paidCents !== line.amountCents && <small>reste de {formatCents(line.paidCents)}</small>}
                  </span>
                  <span className="ui-ma-when">{line.date}</span>
                  <Money cents={line.amountCents} />
                </li>
              ))}
            </ul>
          </section>
        ))}
        {dueCents > 0 && (
          <h3>
            Moins ce qui reste à régler
            <Money cents={-dueCents} strong />
          </h3>
        )}
      </div>
    </section>
  )
}
