// L'agenda sur téléphone : la semaine du jour choisi en pastilles (jusqu'à trois
// points pour ce qui s'y passe), puis les sept jours qui viennent en lignes,
// dans l'ordre de l'horloge. À droite de chaque date, qui veille ; un clic dit
// qui est en renfort (Michael, 2026-12-28).
import { Link } from '@inertiajs/react'
import { useState } from 'react'

import { Avatar, Icon, OPEN_STAY, Rows, Status } from '../ui'
import type { ListDay, Strip } from './types'

export function PhoneAgenda({ strip, list, selected }: { strip: Strip; list: ListDay[]; selected: string }) {
  return (
    <div className="ui-ag-mob">
      <div className="ui-ag-strip">
        <div className="ui-ag-strip-h">
          <h2 className="ui-ag-title">{strip.title}</h2>
          <div className="ui-ag-strip-nav">
            <Link href={strip.previous} className="ui-ibtn" aria-label="Semaine précédente" preserveScroll>
              <Icon name="left" size={20} />
            </Link>
            <Link href={strip.next} className="ui-ibtn" aria-label="Semaine suivante" preserveScroll>
              <Icon name="right" size={20} />
            </Link>
          </div>
        </div>
        <ol className="ui-ag-week-m" aria-label="La semaine">
          {strip.days.map((day) => (
            <li key={day.date}>
              <Link
                href={day.href}
                preserveScroll
                className={['ui-ag-wd', day.date === selected && 'is-sel', day.today && 'is-today'].filter(Boolean).join(' ')}
                aria-current={day.date === selected ? 'date' : undefined}
                aria-label={day.label}
              >
                <span>{day.letter}</span>
                <b>{day.number}</b>
                <i className="ui-ag-dots" aria-hidden="true">
                  {Array.from({ length: day.dots }, (_, index) => (
                    <i key={index} />
                  ))}
                </i>
              </Link>
            </li>
          ))}
        </ol>
      </div>
      {list.map((day) => (
        <section className="ui-ag-lday" key={day.date} aria-labelledby={`ag-l-${day.date}`}>
          <DayHeading day={day} />
          {day.entries.length === 0 ? (
            <p className="ui-ag-lday-empty">Rien ce jour-là.</p>
          ) : (
            <div className="ui-card">
              <div className="ui-card-b">
                <Rows>
                  {day.entries.map((entry, index) => (
                    <Entry key={index} entry={entry} />
                  ))}
                </Rows>
              </div>
            </div>
          )}
        </section>
      ))}
    </div>
  )
}

function DayHeading({ day }: { day: ListDay }) {
  const [open, setOpen] = useState(false)
  const { watchers, backups } = day.watch
  const names = watchers.map((person) => person.name).join(', ') || 'Personne'
  const panel = `ag-w-${day.date}`
  return (
    <>
      <div className="ui-ag-lday-h">
        <h2 className="ui-over" id={`ag-l-${day.date}`}>
          {day.title}
        </h2>
        <button
          type="button"
          className="ui-ag-lwatch"
          aria-expanded={open}
          aria-controls={panel}
          aria-label={`Veille : ${names}. Voir les renforts`}
          onClick={() => setOpen(!open)}
        >
          {watchers.length > 0 ? (
            <span className="ui-avs ui-avs-s">
              {watchers.map((person) => (
                <Avatar key={person.name} person={person} small />
              ))}
            </span>
          ) : (
            <span className="ui-av ui-av-s ui-av-none" aria-hidden="true">
              ?
            </span>
          )}
          <span className="ui-ag-lwatch-n">{names}</span>
          <Icon name="down" size={16} />
        </button>
      </div>
      <div className="ui-ag-lbackup" id={panel} hidden={!open}>
        <b>En renfort</b>
        {backups.length === 0 && <span>Personne</span>}
        {backups.map((person) => (
          <span className="ui-ag-lbackup-p" key={person.name}>
            <Avatar person={person} small />
            {person.name}
          </span>
        ))}
      </div>
    </>
  )
}

function Entry({ entry }: { entry: ListDay['entries'][number] }) {
  const body = (
    <>
      <span className="ui-time">
        {entry.time}
        <small>{entry.kind}</small>
      </span>
      <span className="ui-row-m">
        <span className="ui-row-t">{entry.title}</span>
        {entry.detail && <span className="ui-row-s">{entry.detail}</span>}
        {entry.status && (
          <span className="ui-ag-st">
            <Status {...entry.status} />
          </span>
        )}
      </span>
    </>
  )
  if (entry.stayUrl) {
    return (
      <a className="ui-row ui-row-link" href={entry.stayUrl} {...OPEN_STAY}>
        {body}
        <Icon name="right" size={18} />
      </a>
    )
  }
  return (
    <div className="ui-row">
      {body}
      {entry.event && (
        <span className="ui-ag-star">
          <Icon name="star" size={18} />
        </span>
      )}
    </div>
  )
}
