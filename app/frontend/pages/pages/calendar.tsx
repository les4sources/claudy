// L'AGENDA du Pôle Accueil, en rubans (Michael 2026-10-24) : le mois en
// semaines, chaque séjour en une bande qui court de l'après-midi de son arrivée
// au matin de son départ ; en bas, dans un tiroir, le jour choisi. Sur téléphone,
// la semaine en pastilles puis les sept jours qui viennent. Rendu par
// `PagesController#calendar`, données de `Agenda::PageProps`. L'agenda des
// Sourciers a sa page (`sourciers_agenda/show`).
import { Head } from '@inertiajs/react'
import { memo, useCallback, useState } from 'react'

import { DayDrawer } from '../../components/agenda/DayDrawer'
import { NoteDialog, type NoteDraft } from '../../components/agenda/NoteDialog'
import { PhoneAgenda } from '../../components/agenda/PhoneAgenda'
import type { AgendaProps } from '../../components/agenda/types'
import { WeekGrid } from '../../components/agenda/WeekGrid'
import { Button, PageHeader, Segmented, StayModal } from '../../components/ui'

// Un mois qui change repart à neuf : tiroir, semaines repliées, mode fusion.
export default function Calendar(props: AgendaProps) {
  return (
    <StayModal>
      <Head title={`Agenda · ${props.title}`} />
      <Month key={props.month} {...props} />
    </StayModal>
  )
}

function Month({ title, jump, weeks, pastWeeks, selected, opened, day, strip, list, noteTypes, urls, merge }: AgendaProps) {
  const [open, setOpen] = useState(opened)
  // Sur le mois en cours, les semaines déjà passées sont repliées (Michael
  // 2026-11-29) ; dépliées, elles le restent.
  const [folded, setFolded] = useState(pastWeeks > 0)
  const [note, setNote] = useState<NoteDraft | null>(null)
  const showDay = useCallback(() => setOpen(true), [])
  const close = useCallback(() => setOpen(false), [])

  return (
    <div
      {...(merge && {
        'data-controller': 'stay-merge',
        'data-stay-merge-setup-url-value': merge.setupUrl,
        'data-stay-merge-preview-url-value': merge.previewUrl,
        'data-stay-merge-reset-value': String(merge.reset),
      })}
    >
      {/* Compact : la grille d’abord. */}
      <PageHeader
        dense
        title={title}
        actions={
          <div className="ui-hide-m">
            {/* L'année ne se lit qu'au survol (Michael, 2026-12-22). */}
            <Segmented dense label="Aller au mois" items={jump} />
          </div>
        }
      />
      <div className="ui-ag-desk">
        <div className="ui-ag-grid">
          {folded && (
            <div className="ui-ag-past">
              <Button small icon="up" onClick={() => setFolded(false)}>
                {pastWeeks === 1 ? 'Afficher la semaine précédente' : 'Afficher les semaines précédentes'}
              </Button>
            </div>
          )}
          {weeks.slice(folded ? pastWeeks : 0).map((week) => (
            <WeekGrid key={week.days[0].date} week={week} selected={selected} onDay={showDay} onNote={setNote} />
          ))}
        </div>
        {merge && <SlimFragment className="ui-ag-merge" html={merge.toolbar} />}
        <DayDrawer
          day={day}
          open={open}
          onToggle={() => setOpen(!open)}
          onClose={close}
          onNote={setNote}
          onNewNote={urls.newNote ? () => setNote({ body: '', color: 'yellow', date: day.date, dayLabel: day.title, url: null }) : null}
        />
      </div>
      <PhoneAgenda strip={strip} list={list} selected={selected} />
      {merge && <SlimFragment html={merge.dialogs} />}
      {note && urls.newNote && (
        <NoteDialog note={note} types={noteTypes} createUrl={urls.newNote} onClose={() => setNote(null)} />
      )}
    </div>
  )
}

// Le mode fusion reste en Slim, piloté par `stay_merge_controller.js` (partagé
// avec la fiche client) : posé une fois, React n'y touche plus. À remplacer
// quand la fiche client sera portée.
const SlimFragment = memo(function SlimFragment({ html, className }: { html: string; className?: string }) {
  return <div className={className} dangerouslySetInnerHTML={{ __html: html }} />
})
