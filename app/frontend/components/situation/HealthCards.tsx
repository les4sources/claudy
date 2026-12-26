import { Link } from '@inertiajs/react'

import { BalanceLine } from '../finance/BalanceLine'
import { Status } from '../ui'
import { Figures } from './Figures'
import type { DetailPart, Health } from './types'

type Props = { health: Health; onDetail: (part: DetailPart) => void }

// AUJOURD'HUI : le feu et la phrase de « Peut-on dépenser ? », puis trois
// chiffres qui se lisent sans lexique.
export function TodayCard({ health, onDetail }: Props) {
  const [before, amount, after] = health.phrase
  return (
    <article className="ui-card ui-adm-ent" data-structure={health.id}>
      <header className="ui-adm-ent-h">
        <div>
          <h3 className="ui-adm-ent-n">{health.name}</h3>
          <small>{health.form}</small>
          <Status {...health.status} />
        </div>
      </header>
      <p className="ui-adm-phrase">
        {before}
        {amount && <mark className="ui-hl">{amount}</mark>}
        {after}
      </p>
      <Figures figures={health.today} />
      {health.pending && <p className="ui-adm-note">{health.pending}</p>}
      {health.calculation && <Calculation calculation={health.calculation} onDetail={onDetail} />}
      {health.url && (
        <Link className="ui-card-link ui-adm-zoom" href={health.url}>
          Voir {health.short} en détail
        </Link>
      )}
    </article>
  )
}

// Ce que le verdict additionne, et en clair ce qu'il ne sait pas.
function Calculation({ calculation, onDetail }: { calculation: NonNullable<Health['calculation']>; onDetail: Props['onDetail'] }) {
  return (
    <details className="ui-adm-calc">
      <summary>Comment ce verdict est calculé</summary>
      <div className="ui-acc-hero ui-adm-calc-b">
        <div className="ui-acc-calc-b">
          <dl className="ui-acc-calc-dl">
            {calculation.rows.map(({ label, value, kind, detail }) => (
              <div key={label} className={kind ? `is-${kind}` : undefined}>
                <dt>{label}</dt>
                <dd>
                  {detail ? (
                    <button type="button" onClick={() => onDetail(detail)}>
                      {value}
                    </button>
                  ) : (
                    value
                  )}
                </dd>
              </div>
            ))}
          </dl>
          {calculation.reserves.length > 0 && (
            <ul className="ui-acc-calc-res">
              {calculation.reserves.map((line) => (
                <li key={line}>{line}</li>
              ))}
            </ul>
          )}
        </div>
      </div>
    </details>
  )
}

// LES TROIS PROCHAINS MOIS : la courbe de la banque, ce qui rentre et sort
// (chaque montant ouvre sa liste) et les obligations légales.
export function SoonCard({ health, onDetail }: Props) {
  const { chart, figures, treasuryUrl, deadlines, deadlinesUrl, more } = health.soon
  return (
    <article className="ui-card ui-adm-ent" data-structure={health.id}>
      <header className="ui-adm-ent-h">
        <h3 className="ui-adm-ent-n">{health.name}</h3>
        {treasuryUrl && (
          <a className="ui-card-link" href={treasuryUrl}>
            Trésorerie
          </a>
        )}
      </header>
      {chart ? (
        <div className="ui-adm-soon-b">
          <BalanceLine chart={chart} />
          <Figures figures={figures} onDetail={onDetail} />
        </div>
      ) : (
        <p className="ui-adm-empty">Sans solde vérifié, Claudy ne peut pas projeter son argent.</p>
      )}
      <div className="ui-adm-dl-h">
        <h4>Obligations légales</h4>
        {deadlinesUrl && (
          <a className="ui-card-link" href={deadlinesUrl}>
            Échéancier
          </a>
        )}
      </div>
      {deadlines.length > 0 ? (
        <ul className="ui-adm-due">
          {deadlines.map((deadline) => (
            <li key={deadline.id} className={deadline.late ? 'is-late' : undefined}>
              <span>
                {deadline.url ? <a href={deadline.url}>{deadline.title}</a> : <b>{deadline.title}</b>}
                <small>{deadline.date}</small>
                {deadline.status && <Status {...deadline.status} />}
              </span>
              {deadline.amount && <b>{deadline.amount}</b>}
            </li>
          ))}
        </ul>
      ) : (
        <p className="ui-adm-empty">Rien à tenir dans les trois mois.</p>
      )}
      {more > 0 && health.url && (
        <Link className="ui-card-link ui-adm-zoom" href={health.url}>
          {more === 1 ? 'et 1 autre' : `et ${more} autres`}
        </Link>
      )}
    </article>
  )
}

// PLUS LOIN : les budgets, les prêts, les dettes et ce qu'elle vaut ; sur la
// page d'une structure, chaque dette et chaque prêteur.
export function LaterCard({ health }: { health: Health }) {
  return (
    <article className="ui-card ui-adm-ent" data-structure={health.id}>
      <header className="ui-adm-ent-h">
        <h3 className="ui-adm-ent-n">{health.name}</h3>
      </header>
      <Figures figures={health.later} />
      {health.owed.length > 0 && (
        <ul className="ui-adm-due">
          {health.owed.map((line) => (
            <li key={line.key}>
              <span>
                {line.url ? <a href={line.url}>{line.label}</a> : <b>{line.label}</b>}
                <small>{line.sub}</small>
              </span>
              <b>{line.amount}</b>
            </li>
          ))}
        </ul>
      )}
    </article>
  )
}
