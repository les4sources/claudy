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
import { ActionForm, DecisionForm, PointNoteEditor } from './forms'
import { flatPoints, progressOf } from './progress'
import type { PageProps } from './types'

const keep = { preserveScroll: true, preserveState: true } as const

export function MeetingMode({ props, start, onClose }: { props: PageProps; start: number; onClose: () => void }) {
  const { gathering, lists, decisions, actions, people, editor, urls, futureGatherings, options } = props
  const points = flatPoints(lists)
  const [index, setIndex] = useState(Math.min(start, Math.max(points.length - 1, 0)))
  const { done, total } = progressOf(lists)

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
      <header className="gm-meeting-top">
        <Status kind="pre" label="En réunion" />
        <span className="gm-meeting-title">{gathering.title}</span>
        <span className="gm-meeting-time">{gathering.timeLine}</span>
        <span className="gm-meeting-progress">
          {total > 0 ? `Point ${index + 1} sur ${total}` : 'Aucun point'}
          <span className="gm-meeting-bar" aria-hidden="true">
            <span style={{ width: `${total ? (done / total) * 100 : 0}%` }} />
          </span>
          <span className="ui-sr">
            {done} points traités sur {total}
          </span>
        </span>
        <button type="button" className="gm-meeting-quit" onClick={onClose}>
          Quitter le mode réunion
        </button>
      </header>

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
            <div className="ui-over">
              {current.list.label} · point {index + 1}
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
                <ActionForm key={current.point.id} url={urls.createAction} people={people} compact />
              </section>
            )}
            <p className="gm-small gm-muted">Décisions et actions consignées ici remontent sur la page du rassemblement ; les actions se retrouvent aussi dans le tiroir en bas.</p>
          </aside>
        )}
      </div>

      {options.actions && <ActionsDrawer actions={actions} people={people} />}
    </div>
  )
}
