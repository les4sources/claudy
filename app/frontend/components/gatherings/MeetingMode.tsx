// Le mode réunion : un point à la fois, en plein écran. À gauche le fil des
// points, au centre le point et ses notes (enregistrées au fil de l'eau), à
// droite ce qui en sort : décision et actions. « Traité, point suivant »
// coche le point et passe au suivant.
import { router } from '@inertiajs/react'
import { useEffect, useState } from 'react'

import { Menu, RichTextView, Status } from '../ui'
import { Attachments, togglePoint } from './AgendaPoint'
import { ActionsDrawer } from './ActionsDrawer'
import { CarrierPicker } from './CarrierPicker'
import { flyToDrawer } from './flight'
import { ActionForm, DecisionForm, PointNoteEditor } from './forms'
import { flatPoints, progressOf } from './progress'
import { meetingClock, type MeetingClock } from './timeline'
import type { PageProps } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

export function MeetingMode({ props, start, onClose }: { props: PageProps; start: number; onClose: () => void }) {
  const { gathering, lists, decisions, actions, people, actionPeople, editor, urls, futureGatherings, options } = props
  const points = flatPoints(lists)
  const [index, setIndex] = useState(Math.min(start, Math.max(points.length - 1, 0)))
  const { done, total } = progressOf(lists)
  const now = useNow(15000)
  const clock = meetingClock(now, gathering.startsAt, gathering.endsAt, done, total)

  // Le fond de page ne défile plus sous le mode réunion.
  useEffect(() => {
    const previous = document.body.style.overflow
    document.body.style.overflow = 'hidden'
    return () => {
      document.body.style.overflow = previous
    }
  }, [])

  // Un point reporté quitte la liste : rester dans les bornes.
  useEffect(() => {
    if (index > points.length - 1) setIndex(Math.max(points.length - 1, 0))
  }, [points.length, index])

  const current = points[index]
  const pointDecisions = current ? decisions.filter((decision) => decision.agendaItemId === current.point.id) : []

  const next = () => {
    if (!current) return
    if (!current.point.done) togglePoint(current.point)
    // Le prochain point pas encore traité ; à défaut, le suivant.
    const ahead = points.findIndex((entry, at) => at > index && !entry.point.done)
    if (ahead !== -1) setIndex(ahead)
    else if (index < points.length - 1) setIndex(index + 1)
  }

  return (
    <div className="gm-meeting" role="dialog" aria-modal="true" aria-label={`Mode réunion : ${gathering.title}`}>
      <header className={`gm-meeting-top${clock ? ' has-clock' : ''}`}>
        <Status kind="pre" label="En réunion" />
        <span className="gm-meeting-title">{gathering.title}</span>
        {clock ? (
          <span className="gm-meeting-time">
            <strong>{clock.clock}</strong>
            <span aria-hidden="true">·</span>
            <span className={`gm-clock-text is-${clock.phase}`}>{clock.text}</span>
          </span>
        ) : (
          <span className="gm-meeting-time">{gathering.timeLine}</span>
        )}
        <span className="gm-meeting-progress">
          {clock?.pace && <span className={`gm-pace is-${clock.pace.kind}`}>{clock.pace.label}</span>}
          {total > 0 ? `Point ${index + 1} sur ${total}` : 'Aucun point'}
          {!clock && (
            <span className="gm-meeting-bar" aria-hidden="true">
              <span style={{ width: `${total ? (done / total) * 100 : 0}%` }} />
            </span>
          )}
          <span className="ui-sr">
            {done} points traités sur {total}
          </span>
        </span>
        <button type="button" className="gm-meeting-quit" onClick={onClose}>
          Quitter le mode réunion
        </button>
        {clock && <TimeBand clock={clock} />}
      </header>
      {clock && (
        <div className="gm-clock-scale" aria-hidden="true">
          <span style={{ left: 0 }}>{clock.startLabel}</span>
          {clock.hours.map((hour) => (
            <span key={hour.label} style={{ left: `${hour.at}%` }} className="is-mid">
              {hour.label}
            </span>
          ))}
          <span style={{ right: 0 }}>{clock.endLabel}</span>
        </div>
      )}

      <div className="gm-meeting-body">
        <nav className="gm-meeting-nav" aria-label="Points de l’ordre du jour">
          {lists
            .filter((list) => list.items.length > 0)
            .map((list) => (
              <div key={list.key}>
                <div className="gm-label gm-meeting-list">{list.label}</div>
                {list.items.map((point) => {
                  const at = points.findIndex((entry) => entry.point.id === point.id)
                  return (
                    <button
                      key={point.id}
                      type="button"
                      className={`gm-meeting-li${point.done ? ' is-done' : ''}`}
                      aria-current={at === index ? 'step' : undefined}
                      onClick={() => setIndex(at)}
                    >
                      <span className="gm-dot" aria-hidden="true" />
                      <span className="gm-meeting-li-t">{point.title}</span>
                      {point.done && <span className="ui-sr">(traité)</span>}
                    </button>
                  )
                })}
              </div>
            ))}
        </nav>

        {current ? (
          <main className="gm-meeting-main">
            <div className="gm-meeting-over">
              <span className="ui-over">
                {current.list.label} · point {index + 1}
              </span>
              {clock?.rhythm && (
                <span className={`gm-rhythm is-${clock.rhythm.kind}`}>
                  <svg width="14" height="14" viewBox="0 0 20 20" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
                    <circle cx="10" cy="11" r="7" />
                    <path d="M10 7v4l2.5 2M8 2h4" />
                  </svg>
                  {clock.rhythm.text}
                </span>
              )}
            </div>
            <h1 className={`gm-meeting-h1${current.point.done ? ' is-done' : ''}`}>{current.point.title}</h1>
            <div className="gm-pt-who">
              <CarrierPicker point={current.point} people={people} />
              {current.point.author && <span>· proposé par {current.point.author}</span>}
            </div>
            {current.point.descriptionHtml && <RichTextView html={current.point.descriptionHtml} className="gm-pt-desc" />}
            <Attachments files={current.point.attachments} />
            <div className="gm-meeting-notes">
              <div className="gm-label">Notes de réunion · enregistrées au fil de l’eau</div>
              <PointNoteEditor
                key={current.point.id}
                url={current.point.urls.note}
                initialHtml={current.point.noteHtml}
                editor={editor}
                autosave
                rows="16rem"
              />
            </div>
            <div className="gm-meeting-foot">
              <button type="button" className="ui-btn" disabled={index === 0} onClick={() => setIndex(index - 1)}>
                ← Point précédent
              </button>
              {futureGatherings.length > 0 && (
                <Menu
                  label="Reporter ce point"
                  items={[
                    { heading: 'Reporter au' },
                    ...futureGatherings.map((target) => ({
                      label: target.label,
                      onSelect: () => router.patch(current.point.urls.move, { target_gathering_id: target.id }, keep),
                    })),
                  ]}
                >
                  <span className="gm-meeting-defer">Reporter…</span>
                </Menu>
              )}
              <button type="button" className="ui-btn ui-btn-p gm-push" onClick={next}>
                {index < points.length - 1 ? 'Traité, point suivant' : current.point.done ? 'Dernier point' : 'Traité, c’est le dernier'}
              </button>
            </div>
          </main>
        ) : (
          <main className="gm-meeting-main">
            <p className="gm-muted">Pas de point à l’ordre du jour.</p>
          </main>
        )}

        {current && (
          <aside className="gm-meeting-side" aria-label="Ce qui sort de ce point">
            {options.decisions && (
              <section>
                <h2 className="ui-h3">Décision sur ce point</h2>
                {pointDecisions.map((decision) => (
                  <a key={decision.id} className="gm-decided" href={decision.url}>
                    <span className="ui-st ui-st-ok">Décidé</span>
                    <span>
                      <strong>{decision.title}</strong> · {decision.summary}
                    </span>
                  </a>
                ))}
                <DecisionForm
                  key={current.point.id}
                  url={urls.createDecision}
                  gatheringId={gathering.id}
                  agendaItemId={current.point.id}
                  fullFormUrl={current.point.urls.newDecision}
                />
              </section>
            )}
            {options.actions && (
              <section>
                <h2 className="ui-h3">Une action à en tirer</h2>
                <ActionForm key={current.point.id} url={urls.createAction} people={actionPeople} compact onAdded={flyToDrawer} />
              </section>
            )}
            <p className="gm-small gm-muted">Décisions et actions consignées ici remontent sur la page du rassemblement ; les actions se retrouvent aussi dans le tiroir en bas.</p>
          </aside>
        )}
      </div>

      {options.actions && <ActionsDrawer actions={actions} people={actionPeople} />}
    </div>
  )
}

// La bande du temps, au bas de l'en-tête : le temps écoulé, les heures
// pleines, et un trait jaune pour la part des points traités.
function TimeBand({ clock }: { clock: MeetingClock }) {
  return (
    <div
      className={`gm-band is-${clock.phase}`}
      role="progressbar"
      aria-label={`Temps écoulé de ${clock.startLabel} à ${clock.endLabel}`}
      aria-valuemin={0}
      aria-valuemax={100}
      aria-valuenow={Math.round(clock.pct)}
      aria-valuetext={`${clock.clock}, ${clock.text}`}
    >
      <span className="gm-band-fill" style={{ width: `${clock.pct}%` }} />
      {clock.hours.map((hour) => (
        <span key={hour.label} className="gm-band-tick" style={{ left: `${hour.at}%` }} />
      ))}
      <span className="gm-band-agenda" style={{ left: `${clock.agendaPct}%` }} title="Où on en est dans l’ordre du jour" />
    </div>
  )
}

// L'heure qui avance, relue toutes les `every` millisecondes.
function useNow(every: number): Date {
  const [now, setNow] = useState(() => new Date())
  useEffect(() => {
    const timer = window.setInterval(() => setNow(new Date()), every)
    return () => window.clearInterval(timer)
  }, [every])
  return now
}
