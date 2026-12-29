import type { MouseEvent } from 'react'

import { Code, Money } from '../ui'
import type { Outstanding } from './types'

// CE QUI RESTE À PAYER, poste par poste (Michael, 2026-09-20 : « quand on paie
// 345 €, c'est pour nos charges, pas pour régler d'autres dettes »). Une avance
// se dit à part : elle n'éteint pas les autres postes.
// `hideAdvances` : la carte « En sa faveur », juste en dessous, les détaille.
type Props = { outstanding: Outstanding; code: string; onOpen?: (url: string) => void; hideAdvances?: boolean }

export function OutstandingCard({ outstanding, code, onOpen, hideAdvances = false }: Props) {
  if (outstanding.totalCents === 0) {
    if (outstanding.advanceCents === 0) return null
    return (
      <section className="ui-card ui-ma-card is-credit" aria-label="Rien à régler">
        <header className="ui-ma-h">
          <div>
            <h2>Rien à régler</h2>
            <p>Le compte est en avance sur ses consommations.</p>
          </div>
          <span className="ui-ma-total">
            <Money cents={outstanding.advanceCents} strong />
          </span>
        </header>
      </section>
    )
  }
  return (
    <section className="ui-card ui-ma-card is-due" aria-labelledby="a-regler">
      <header className="ui-ma-h">
        <div>
          <h2 id="a-regler">À régler</h2>
          {outstanding.since && <p>En attente depuis {outstanding.since}.</p>}
        </div>
        <span className="ui-ma-total">
          <Money cents={outstanding.totalCents} strong />
        </span>
      </header>
      <ul className="ui-ma-postes">
        {outstanding.postes.map((poste) => (
          <li key={poste.label}>
            <span>
              {poste.label}
              <small>
                {poste.count} ligne{poste.count > 1 ? 's' : ''}
              </small>
            </span>
            <PosteAmount cents={poste.amountCents} label={poste.label} url={poste.url} onOpen={onOpen} />
          </li>
        ))}
      </ul>
      {!hideAdvances && outstanding.advances.length > 0 && (
        <div className="ui-ma-adv">
          <p>
            <b>Déjà versé en avance.</b> Cette avance reste sur son poste, elle n’éteint pas les autres.
          </p>
          <ul>
            {outstanding.advances.map((advance) => (
              <li key={advance.label}>
                <span>{advance.label}</span>
                <Money cents={advance.amountCents} />
              </li>
            ))}
          </ul>
        </div>
      )}
      <p className="ui-ma-how">
        Un virement qui porte le code <Code>{code}</Code> en communication se retrouve tout seul dans « À affecter ». C’est de là qu’on choisit le
        poste qu’il éteint : rien ne s’impute sans ce geste.
      </p>
    </section>
  )
}

function PosteAmount({ cents, label, url, onOpen }: { cents: number; label: string; url?: string; onOpen?: (url: string) => void }) {
  if (!url || !onOpen) return <Money cents={cents} strong />
  const open = (event: MouseEvent) => {
    if (event.metaKey || event.ctrlKey || event.shiftKey) return
    event.preventDefault()
    onOpen(url)
  }
  return (
    <a href={url} aria-label={`Voir le détail du poste ${label}`} onClick={open}>
      <Money cents={cents} strong />
    </a>
  )
}
