// Un mois du planning mural des Sourciers : une ligne par jour. Les filets d'une
// même période se touchent d'une ligne à l'autre. Sur téléphone, les jours vides
// et ceux déjà passés du mois en cours s'effacent.
import { useId, type CSSProperties } from 'react'

import { AddMoment } from './AddMoment'
import type { QuarterAdd, QuarterDay, QuarterLabel, QuarterProps } from './quarter_types'

const classes = (...names: (string | false | undefined)[]) => names.filter(Boolean).join(' ')
const ribbon = (color: string) => ({ '--rib': color }) as CSSProperties

export function QuarterMonth({ month, add }: { month: QuarterProps['months'][number]; add: QuarterAdd | null }) {
  return (
    <section className="ui-qm" aria-labelledby={`mois-${month.id}`}>
      <header className="ui-qm-h">
        <h2 id={`mois-${month.id}`}>{month.name}</h2>
      </header>
      <ol className="ui-qm-days">
        {month.days.map((day) => (
          <Day key={day.date} day={day} add={add} />
        ))}
      </ol>
    </section>
  )
}

function Day({ day, add }: { day: QuarterDay; add: QuarterAdd | null }) {
  return (
    <li
      id={`jour-${day.date}`}
      aria-current={day.today ? 'date' : undefined}
      className={classes(
        'ui-qd',
        day.weekend && 'is-we',
        day.today && 'is-today',
        day.past && 'is-past',
        day.labels.length === 0 && 'is-empty',
        day.off && 'is-off',
        day.monday && 'is-monday',
      )}
    >
      {day.cycle && (
        <i className={classes('ui-qd-cycle', day.cycle.first && 'is-first', day.cycle.last && 'is-last')} aria-hidden="true">
          <span className="ui-tip">{day.cycle.label}</span>
        </i>
      )}
      <time className="ui-qd-d" dateTime={day.date}>
        <span>{day.weekday}</span>
        <b>{day.number}</b>
      </time>
      <div className="ui-qd-bars" aria-hidden="true">
        {day.bars.map((bar, lane) =>
          bar ? (
            <i key={lane} className={classes(bar.quiet && 'is-quiet', bar.first && 'is-first', bar.last && 'is-last')} style={ribbon(bar.color)} title={bar.name} />
          ) : (
            <i key={lane} className="is-none" />
          ),
        )}
      </div>
      <div className="ui-qd-b">
        {day.today && <span className="ui-qd-now">Aujourd’hui</span>}
        {day.labels.map((label) => (
          <Label key={label.id} label={label} />
        ))}
      </div>
      {add && <AddMoment day={day} add={add} />}
    </li>
  )
}

function Label({ label }: { label: QuarterLabel }) {
  const id = useId()
  const { details } = label
  return (
    <span className="ui-ql-w">
      <a className={`ui-ql ui-ql-${label.kind}`} style={ribbon(label.color)} href={label.url} aria-describedby={details ? id : undefined}>
        {label.time && <small>{label.time}</small>}
        <b>{label.name}</b>
        {label.endsOn && <small>→ {label.endsOn}</small>}
      </a>
      {details && (
        <span className="ui-ql-pop" role="tooltip" id={id}>
          <b>{label.name}</b>
          <span>{[details.category !== label.name && details.category, details.moment].filter(Boolean).join(' · ')}</span>
          {details.location && <span>{details.location}</span>}
          {details.notes && <span className="ui-ql-n">{details.notes}</span>}
        </span>
      )}
    </span>
  )
}
