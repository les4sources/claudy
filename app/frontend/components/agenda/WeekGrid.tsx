// Une semaine de l'agenda : sept colonnes (le fond), l'en-tête des jours, puis
// les bandes sur une grille de quatorze demi-journées, et les notes du jour sur
// une dernière ligne.
import { Link } from '@inertiajs/react'
import type { CSSProperties } from 'react'

import { useStayMerge } from '../stays/StayMerge'
import { Avatar, Icon, OPEN_STAY, PlatformIcon } from '../ui'
import { AirbnbRow } from './AirbnbRow'
import { Halls, House, Tiny } from './House'
import type { AirbnbReservation, Cell, Note, RibbonData, Week } from './types'

const classes = (...names: (string | false | null)[]) => names.filter(Boolean).join(' ')

export function WeekGrid({
  week,
  airbnb,
  selected,
  onDay,
  onNote,
  onNewNote,
}: {
  week: Week
  airbnb: AirbnbReservation[]
  selected: string
  // Le jour cliqué vient d'arriver dans le tiroir.
  onDay: () => void
  onNote: (note: Note) => void
  // Écrire une note sans passer par le tiroir ; null = lecture seule.
  onNewNote: ((day: Cell) => void) | null
}) {
  const state = (day: Cell) => classes(day.today && 'is-today', day.out && 'is-out', day.date === selected && 'is-sel')
  const today = week.days.findIndex((day) => day.today)
  const notesRow = week.ribbons.length + week.free.length > 0 ? week.lanes + 1 : 1
  return (
    <section
      className={classes('ui-ag-week', today >= 0 && 'has-today', today === 0 && 'is-today-first', today === 6 && 'is-today-last')}
      aria-label={week.label}
      style={{ '--lanes': week.lanes, '--today': today } as CSSProperties}
    >
      {/* L'onglet qui dépasse de la semaine, au-dessus de la colonne du jour. */}
      {today >= 0 && (
        <span className="ui-ag-now" aria-hidden="true">
          Aujourd’hui
        </span>
      )}
      <div className="ui-ag-cols" aria-hidden="true">
        {week.days.map((day) => (
          <i key={day.date} className={state(day)} />
        ))}
      </div>
      <div className="ui-ag-days">
        {week.days.map((day) => (
          <div key={day.date} className="ui-ag-day-c">
            {/* Choisir un jour ne redemande pas la grille à Rails. */}
            <Link
              href={day.href}
              except={['weeks', 'airbnb', 'merge']}
              preserveState
              preserveScroll
              onSuccess={onDay}
              className={classes('ui-ag-day', state(day))}
              aria-current={day.today ? 'date' : undefined}
              aria-label={classes(day.today && 'Aujourd’hui ·', day.label, day.watch && `· ${day.watch}`)}
            >
              <b>{day.number}</b>
              <span>{day.short}</span>
              {day.watch && (
                <span className="ui-ag-day-w" title={day.watch}>
                  {day.watchers.map((person) => (
                    <Avatar key={person.name} person={person} small />
                  ))}
                </span>
              )}
            </Link>
            {onNewNote && (
              <button
                type="button"
                className="ui-ag-day-n"
                title="Ajouter une note"
                aria-label={`Ajouter une note, ${day.label.toLowerCase()}`}
                aria-haspopup="dialog"
                onClick={() => onNewNote(day)}
              >
                <Icon name="plus" size={16} />
              </button>
            )}
          </div>
        ))}
      </div>
      <div className="ui-ag-lanes">
        {/* Les gîtes ont leur ligne, prise ou pas (Michael, 2027-01-01). */}
        {week.free.map((gite) => (
          <span
            key={`${gite.lane}-${gite.start}`}
            className="ui-ag-free-g"
            style={{ gridColumn: `${gite.start + 1} / span ${gite.span}`, gridRow: gite.lane + 1 }}
          >
            {gite.span > 1 && `${gite.name} libre`}
          </span>
        ))}
        {week.ribbons.map((ribbon) => (
          <Ribbon key={ribbon.key} ribbon={ribbon} />
        ))}
        {week.days.map(
          (day, index) =>
            day.notes.length > 0 && (
              <div key={day.date} className="ui-ag-notes" style={{ gridColumn: `${2 * index + 1} / span 2`, gridRow: notesRow }}>
                {day.notes.map((note) => (
                  <PostIt key={note.id} note={note} onOpen={onNote} />
                ))}
              </div>
            ),
        )}
      </div>
      <AirbnbRow reservations={airbnb} monday={week.days[0].date} />
    </section>
  )
}

// Une bande. Couleur = le lieu ; statut = forme (plein, hachuré, pointillé) et
// mot dans l'intitulé lu ; coupée par la semaine, elle perd son arrondi du côté
// où elle continue. Un séjour ouvre sa fiche ; en mode fusion, le clic le choisit
// (`stays/StayMerge`). Le reste mène à sa page quand le rôle la lit.
function Ribbon({ ribbon }: { ribbon: RibbonData }) {
  const { stay, href } = ribbon
  const { active, picked, toggle } = useStayMerge()
  const chosen = stay !== null && picked.some((one) => one.id === stay.id)
  const common = {
    className: classes(
      'ui-rib',
      `ui-rib-${ribbon.status}`,
      `ui-rib-k-${ribbon.family}`,
      ribbon.contLeft && 'is-cl',
      ribbon.contRight && 'is-cr',
      ribbon.span <= 2 && 'is-short',
      ribbon.span === 1 && 'is-tiny',
      active && (chosen ? 'is-picked' : 'is-dim'),
    ),
    style: { gridColumn: `${ribbon.start + 1} / span ${ribbon.span}`, gridRow: `${ribbon.lane + 1} / span ${ribbon.rows}` },
    title: ribbon.label,
  }
  const content = (
    <>
      {chosen ? (
        <Icon name="check" size={15} />
      ) : ribbon.house.length > 0 ? (
        <House floors={ribbon.house} />
      ) : ribbon.halls.length > 0 ? (
        <Halls halls={ribbon.halls} />
      ) : ribbon.family === 'tiny' ? (
        <Tiny />
      ) : (
        ribbon.icon && <Icon name={ribbon.icon} size={15} />
      )}
      <span className="ui-rib-t">
        <b>{ribbon.title}</b>
        {ribbon.detail && <small>{ribbon.detail}</small>}
      </span>
      {ribbon.platform && (
        <span className={`ui-rib-ota is-${ribbon.platform}`} aria-hidden="true">
          <PlatformIcon platform={ribbon.platform} />
        </span>
      )}
    </>
  )
  if (active && stay) {
    return (
      <button type="button" {...common} aria-label={ribbon.label} aria-pressed={chosen} onClick={() => toggle(stay)}>
        {content}
      </button>
    )
  }
  if (!href) return <span {...common}>{content}</span>
  return (
    <a {...common} href={href} aria-label={ribbon.label} {...(stay && OPEN_STAY)}>
      {content}
    </a>
  )
}

function PostIt({ note, onOpen }: { note: Note; onOpen: (note: Note) => void }) {
  const props = {
    className: `ui-ag-dnote ui-postit ui-postit-${note.color}`,
    title: [note.type, note.body].filter(Boolean).join(' · '),
  }
  if (!note.url) {
    return (
      <span {...props}>
        <span>{note.body}</span>
      </span>
    )
  }
  return (
    <button type="button" {...props} onClick={() => onOpen(note)}>
      <span>{note.body}</span>
    </button>
  )
}
