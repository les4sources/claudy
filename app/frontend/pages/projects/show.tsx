// Un projet (Michael, 2026-12-30) : une seule colonne, L'essentiel puis un
// onglet par élément, et une seule barre pour tout ajouter.
// Rendu par `ProjectsController#show` (`Projects::SpaceProps`).
import { Head } from '@inertiajs/react'
import { useState } from 'react'

import { AddBar, kindFor, type AddKind } from '../../components/projects/AddBar'
import { Documents } from '../../components/projects/Documents'
import { Header } from '../../components/projects/Header'
import { Notes } from '../../components/projects/Notes'
import { Now } from '../../components/projects/Now'
import { Tasks } from '../../components/projects/Tasks'
import { Topics } from '../../components/projects/Topics'
import type { Space } from '../../components/projects/types'
import { Icon, Tabs } from '../../components/ui'

export default function Show(props: Space) {
  const { project, view, tabs, urls, draft } = props
  const [kind, setKind] = useState<AddKind>(draft ? 'topic' : kindFor(view))
  const [chosen, setChosen] = useState(Boolean(draft))
  // Dans une discussion, on écrit dans la discussion : la barre s'efface.
  const [reopened, setReopened] = useState(false)
  // Pendant qu'on écrit une note aussi.
  const [writing, setWriting] = useState(Boolean(props.note?.writing))
  const start = (next: AddKind) => {
    setKind(next)
    setChosen(true)
    setReopened(true)
  }

  return (
    <div className="pj">
      <Head title={project.name} />
      <Header project={project} point={props.point} pointing={props.pointing} empty={Boolean(props.now?.empty)} urls={urls} />
      <div className="pj-tabs">
        <Tabs label="Le projet" items={tabs} />
      </div>
      {view === 'now' && props.now && <Now now={props.now} groups={props.groups ?? []} freeUrl={urls.freeTasks} editUrl={urls.edit} onStart={start} />}
      {view === 'tasks' && <Tasks groups={props.groups ?? []} initialFilter={props.filter ?? 'open'} openTask={props.openTask ?? null} projectId={project.id} bundlesUrl={urls.bundles} />}
      {view === 'topics' && <Topics topics={props.topics ?? []} topic={props.topic ?? null} listUrl={urls.topicList} />}
      {view === 'notes' && <Notes notes={props.notes ?? []} note={props.note ?? null} listUrl={urls.noteList} onWriting={setWriting} />}
      {view === 'documents' && <Documents documents={props.documents ?? []} folder={props.folder ?? null} />}
      {props.topic && !reopened ? (
        <p className="pj-again">
          <button type="button" className="pj-lnk" onClick={() => start('topic')}>
            <Icon name="plus" size={16} />
            Lancer une autre discussion
          </button>
        </p>
      ) : writing ? null : (
        <AddBar kind={kind} focused={chosen} onKind={start} projectId={project.id} bundles={props.bundles} draft={draft} urls={urls} />
      )}
    </div>
  )
}
