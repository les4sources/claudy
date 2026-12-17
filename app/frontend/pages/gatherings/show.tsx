// La page d'un rassemblement (Michael 2026-12-17, maquette :
// https://claude.ai/artifact/YXjvbMfgW2v4jNQB4Lu58d). Rendue par
// `GatheringsController#show`, données de `Gatherings::PageProps`.
//
// En-tête qui dit l'essentiel, avancement par temps, onglets (ordre du jour,
// notes partagées, compte-rendu, discussion), rail des actions et décisions,
// et le mode réunion : un point à la fois. Les sections suivent les options du
// type de rassemblement (`Gathering#shows?`).
import { Head, usePage } from '@inertiajs/react'
import { useEffect, useRef, useState } from 'react'

import { Agenda, ProgressBar } from '../../components/gatherings/Agenda'
import { MeetingMode } from '../../components/gatherings/MeetingMode'
import { agendaPhrase, meetingLabel, resumeIndex } from '../../components/gatherings/progress'
import { Rail } from '../../components/gatherings/Rail'
import type { PageProps } from '../../components/gatherings/types'
import { Discussion, Report, SharedNotes } from '../../components/gatherings/Writing'
import { Icon, Status } from '../../components/ui'

export type { PageProps as Props } from '../../components/gatherings/types'

type Tab = 'agenda' | 'notes' | 'report' | 'talk'

export default function Show(props: PageProps) {
  const { gathering, options, lists, decisions, people, actionPeople, editor, futureGatherings, urls, comments } = props
  const pointCount = lists.reduce((sum, list) => sum + list.items.length, 0)

  const tabs: { key: Tab; label: string; count?: number }[] = [
    ...(options.agenda ? [{ key: 'agenda' as Tab, label: 'Ordre du jour', count: pointCount }] : []),
    ...(options.notes ? [{ key: 'notes' as Tab, label: 'Notes partagées' }] : []),
    ...(options.report ? [{ key: 'report' as Tab, label: 'Compte-rendu' }] : []),
    { key: 'talk', label: 'Discussion', count: comments.length || undefined },
  ]
  const [tab, setTab] = useState<Tab>(tabs[0].key)
  const [meeting, setMeeting] = useState(false)
  const nothingEnabled = !options.agenda && !options.actions && !options.notes && !options.report

  return (
    <>
      <Head title={gathering.title} />
      <FlashToast />

      <nav className="gm-crumbs" aria-label="Fil d’Ariane">
        <a href={urls.index}>Rassemblements</a>
      </nav>

      <header className="ui-phead gm-head">
        <div className="ui-phead-t">
          <div className="gm-head-tags">
            {gathering.category && <span className="gm-tag">{gathering.category}</span>}
            <Status kind={gathering.status.kind} label={gathering.status.label} />
            {gathering.teams.length === 0 && <span className="gm-muted gm-small">Transversal · tout le collectif</span>}
          </div>
          <h1 className="ui-h1">{gathering.title}</h1>
          <p className="ui-phrase gm-phrase">
            {gathering.when}.{' '}
            {options.agenda && <mark className="gm-mark">{agendaPhrase(lists, gathering.status.kind)}</mark>}
          </p>
        </div>
        <div className="ui-actions gm-head-act">
          <a className="ui-btn gm-ghost" href={urls.agenda}>
            <Icon name="calendar" size={18} />
            Agenda
          </a>
          <a className="ui-btn" href={urls.edit}>
            Modifier
          </a>
          {options.agenda && pointCount > 0 && (
            <button
              type="button"
              className={`ui-btn${gathering.status.kind === 'ok' ? '' : ' ui-btn-p'}`}
              onClick={() => setMeeting(true)}
            >
              <svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
                <path d="M7 4v16l13-8z" />
              </svg>
              {meetingLabel(lists, gathering.status.kind)}
            </button>
          )}
        </div>
      </header>

      {options.agenda && <ProgressBar lists={lists} />}

      <div className="gm-layout">
        <div className="gm-main">
          {nothingEnabled && (
            <p className="ui-card gm-empty-options">
              Aucune option n’est activée pour ce type de rassemblement : ni ordre du jour, ni actions, ni notes, ni
              compte-rendu.{' '}
              {urls.category && <a href={urls.category}>Choisir ses options</a>}
            </p>
          )}
          <div role="tablist" aria-label="Sections du rassemblement" className="gm-tabs">
            {tabs.map((entry) => (
              <button
                key={entry.key}
                type="button"
                role="tab"
                id={`gm-tab-${entry.key}`}
                aria-selected={tab === entry.key}
                aria-controls={`gm-panel-${entry.key}`}
                className="gm-tab"
                onClick={() => setTab(entry.key)}
              >
                {entry.label}
                {entry.count !== undefined && <span className="gm-tab-n">{entry.count}</span>}
              </button>
            ))}
          </div>

          <div role="tabpanel" id={`gm-panel-${tab}`} aria-labelledby={`gm-tab-${tab}`}>
            {tab === 'agenda' && (
              <Agenda
                props={props}
                context={{
                  gatheringId: gathering.id,
                  people,
                  actionPeople,
                  editor,
                  futureGatherings,
                  decisions,
                  urls: { createAction: urls.createAction, createDecision: urls.createDecision },
                }}
              />
            )}
            {tab === 'notes' && <SharedNotes url={urls.updateNotes} html={props.notesHtml} editor={editor} />}
            {tab === 'report' && (
              <Report url={urls.updateReport} html={props.reportHtml} editor={editor} lists={lists} decisions={decisions} />
            )}
            {tab === 'talk' && <Discussion comments={comments} url={urls.comments} gatheringId={gathering.id} editor={editor} />}
          </div>
        </div>

        <Rail props={props} />
      </div>

      {meeting && <MeetingMode props={props} start={resumeIndex(lists)} onClose={() => setMeeting(false)} />}
    </>
  )
}

// Le message d'un geste (« Point ajouté », une erreur) qui revient d'une
// redirection Inertia. Au premier chargement, le layout l'affiche déjà.
function FlashToast() {
  const { flash } = usePage()
  const first = useRef(true)
  const [message, setMessage] = useState<{ text: string; alert: boolean } | null>(null)

  useEffect(() => {
    if (first.current) {
      first.current = false
      return
    }
    const text = flash?.alert ?? flash?.notice
    if (!text) return
    setMessage({ text, alert: Boolean(flash?.alert) })
    const timer = window.setTimeout(() => setMessage(null), 4000)
    return () => window.clearTimeout(timer)
  }, [flash])

  if (!message) return null
  return (
    <div className={`gm-toast${message.alert ? ' is-alert' : ''}`} role={message.alert ? 'alert' : 'status'}>
      {message.text}
    </div>
  )
}
