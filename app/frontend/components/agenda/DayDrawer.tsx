// Le jour choisi, dans un tiroir collé au bas de l'écran (Michael 2026-11-12) :
// le calendrier garde toute la largeur. Il ne paraît que quand on choisit un jour
// (Michael 2026-12-30), et se ferme par sa croix ou par Échap. Aucun montant.
import { useEffect, type ReactNode } from 'react'

import { Avatar, Button, Empty, IconButton, OPEN_STAY } from '../ui'
import type { DayPanel, Note } from './types'

const EXCERPT = 160

export function DayDrawer({
  day,
  onClose,
  onNote,
  onNewNote,
}: {
  day: DayPanel
  onClose: () => void
  onNote: (note: Note) => void
  // null = lecture seule.
  onNewNote: (() => void) | null
}) {
  useEffect(() => {
    const onKey = (event: KeyboardEvent) => {
      if (event.key !== 'Escape' || event.defaultPrevented) return
      // Échap ferme d'abord une fenêtre ouverte par-dessus, pas le tiroir.
      if (document.querySelector('dialog[open]')) return
      onClose()
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [onClose])

  const { watch } = day
  const isEmpty = [day.groups, day.spaces, day.meals, day.notes].every((list) => list.length === 0)
  return (
    <aside className="ui-ag-drawer" aria-label="Le jour choisi">
      <section className="ui-ag-panel" aria-labelledby="ag-day-title">
        <div className="ui-ag-drawer-h">
          <div className="ui-ag-panel-t">
            <h2 className="ui-h2" id="ag-day-title" aria-live="polite">
              {day.title}
            </h2>
            {day.tag && <span className="ui-ag-tag">{day.tag}</span>}
          </div>
          <div className="ui-ag-free">
            <span>Libre ce soir</span>
            <b>{day.free}</b>
          </div>
          {/* Les renforts d'abord : chacun passe sous le suivant, qui veille
              (le dernier) reste devant. */}
          <a className="ui-ag-watch" href={day.sheetUrl} title={watch.label} aria-label={watch.label}>
            {watch.more > 0 && (
              <span className="ui-av ui-av-s ui-av-more ui-ag-backup" aria-hidden="true">
                +{watch.more}
              </span>
            )}
            {[...watch.backups].reverse().map((person) => (
              <span className="ui-ag-backup" key={person.name}>
                <Avatar person={person} small />
              </span>
            ))}
            {watch.watchers.map((person) => (
              <Avatar key={person.name} person={person} />
            ))}
            {watch.watchers.length === 0 && (
              <span className="ui-av ui-av-none" aria-hidden="true">
                ?
              </span>
            )}
          </a>
          <IconButton icon="x" outlined label="Fermer le détail du jour" onClick={onClose} />
        </div>
        <div className="ui-ag-drawer-b">
          <div className="ui-ag-drawer-cols">
            {isEmpty && <Empty>Rien de prévu ce jour-là.</Empty>}
            {day.groups.map((group) => (
              <Group key={group.title} title={group.title}>
                {group.entries.map((entry, index) => (
                  <li key={index}>
                    {entry.stayUrl ? (
                      <a href={entry.stayUrl} {...OPEN_STAY}>
                        {entry.label}
                      </a>
                    ) : (
                      <span>{entry.label}</span>
                    )}
                    {entry.people && <b>{entry.people}</b>}
                  </li>
                ))}
              </Group>
            ))}
            {day.spaces.length > 0 && (
              <Group title="Espaces">
                {day.spaces.map((space, index) => (
                  <li key={index}>
                    <span>{space.label}</span>
                    {space.when && <b>{space.when}</b>}
                  </li>
                ))}
              </Group>
            )}
            {day.meals.length > 0 && (
              <Group title="Cuisine">
                {day.meals.map((meal) => (
                  <li key={meal.label}>
                    <span>{meal.label}</span>
                    {meal.covers && <b>{meal.covers}</b>}
                  </li>
                ))}
              </Group>
            )}
            {day.notes.length > 0 && (
              <Group title="Pour l’équipe" list="ui-postits">
                {day.notes.map((note) => (
                  <li key={note.id} className={`ui-postit ui-postit-${note.color}`} title={note.type ?? undefined}>
                    {note.url ? (
                      <button type="button" onClick={() => onNote(note)}>
                        {excerpt(note.body)}
                      </button>
                    ) : (
                      <span>{excerpt(note.body)}</span>
                    )}
                  </li>
                ))}
              </Group>
            )}
          </div>
          <div className="ui-ag-panel-act">
            <Button href={day.sheetUrl}>
              Ouvrir la journée
            </Button>
            {onNewNote && (
              <Button small icon="pencil" onClick={onNewNote}>
                Note
              </Button>
            )}
            {day.newStayUrl && (
              <Button small icon="plus" href={day.newStayUrl}>
                Séjour ce jour-là
              </Button>
            )}
          </div>
        </div>
      </section>
    </aside>
  )
}

function Group({ title, list = 'ui-ag-kv', children }: { title: string; list?: string; children: ReactNode }) {
  return (
    <div className="ui-ag-grp">
      <h3 className="ui-over ui-ag-sub">{title}</h3>
      <ul className={list}>{children}</ul>
    </div>
  )
}

function excerpt(body: string) {
  const text = body.replace(/\s+/g, ' ').trim()
  return text.length > EXCERPT ? `${text.slice(0, EXCERPT - 1).trimEnd()}…` : text
}
