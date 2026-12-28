// L'AGENDA du Pôle Accueil, en rubans (Michael 2026-10-24) : le mois en
// semaines, chaque séjour en une bande qui court de l'après-midi de son arrivée
// au matin de son départ ; en bas, dans un tiroir, le jour choisi. Sur téléphone,
// la semaine en pastilles puis les sept jours qui viennent. Rendu par
// `PagesController#calendar`, données de `Agenda::PageProps`. L'agenda des
// Sourciers a sa page (`sourciers_agenda/show`).
import { Head } from '@inertiajs/react'
import { useCallback, useState } from 'react'

import { DayDrawer } from '../../components/agenda/DayDrawer'
import { NoteDialog, type NoteDraft } from '../../components/agenda/NoteDialog'
import { PhoneAgenda } from '../../components/agenda/PhoneAgenda'
import type { AgendaProps } from '../../components/agenda/types'
import { WeekGrid } from '../../components/agenda/WeekGrid'
import { StayMerge, StayMergeToggle } from '../../components/stays/StayMerge'
import { Button, Notice, PageHeader, Segmented, StayModal } from '../../components/ui'

// Un mois qui change repart à neuf (tiroir, semaines repliées), sauf la fusion :
// on peut choisir un séjour en octobre et son doublon en novembre.
export default function Calendar(props: AgendaProps) {
  return (
    <StayModal>
      <Head title={`Agenda · ${props.title}`} />
      <StayMerge urls={props.merge}>
        <Month key={props.month} {...props} />
      </StayMerge>
    </StayModal>
  )
}

function Month({ title, jump, weeks, pastWeeks, airbnb, selected, opened, day, strip, list, noteTypes, urls, merge }: AgendaProps) {
  const [open, setOpen] = useState(opened)
  // Sur le mois en cours, les semaines déjà passées sont repliées (Michael
  // 2026-11-29) ; dépliées, elles le restent.
  const [folded, setFolded] = useState(pastWeeks > 0)
  const [note, setNote] = useState<NoteDraft | null>(null)
  const showDay = useCallback(() => setOpen(true), [])
  const close = useCallback(() => setOpen(false), [])
  const writeNote = (date: string, dayLabel: string) => setNote({ body: '', color: 'yellow', date, dayLabel, url: null })

  return (
    <>
      {/* Compact : la grille d’abord. */}
      {/* Sur téléphone, le mois se lit au-dessus de la semaine en pastilles. */}
      <div className="ui-hide-m">
        {/* L'année ne se lit qu'au survol (Michael, 2026-12-22). */}
        <PageHeader dense title={title} actions={<Segmented dense label="Aller au mois" items={jump} />} />
      </div>
      <div className="ui-ag-desk">
        <div className="ui-ag-grid">
          {airbnb.problem && (
            <Notice tone="todo" action={airbnb.settingsUrl && <Button small href={airbnb.settingsUrl}>Voir les liens Airbnb</Button>}>
              {airbnb.problem}
            </Notice>
          )}
          {folded && (
            <div className="ui-ag-past">
              <Button small icon="up" onClick={() => setFolded(false)}>
                {pastWeeks === 1 ? 'Afficher la semaine précédente' : 'Afficher les semaines précédentes'}
              </Button>
            </div>
          )}
          {weeks.slice(folded ? pastWeeks : 0).map((week) => (
            <WeekGrid key={week.days[0].date} week={week} airbnb={airbnb.reservations} selected={selected} onDay={showDay} onNote={setNote} onNewNote={urls.newNote ? (cell) => writeNote(cell.date, cell.label) : null} />
          ))}
        </div>
        {merge && <StayMergeToggle />}
        <DayDrawer
          day={day}
          open={open}
          onToggle={() => setOpen(!open)}
          onClose={close}
          onNote={setNote}
          onNewNote={urls.newNote ? () => writeNote(day.date, day.title) : null}
        />
      </div>
      <PhoneAgenda strip={strip} list={list} selected={selected} />
      {note && urls.newNote && (
        <NoteDialog note={note} types={noteTypes} createUrl={urls.newNote} onClose={() => setNote(null)} />
      )}
    </>
  )
}
