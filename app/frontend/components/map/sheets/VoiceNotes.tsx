import { useState } from 'react'

import { Button, FileField, TextField } from '../../ui'
import { useGesture } from './context'
import { Errors, Part, Prose, Remove } from './parts'
import { minutes, useRecorder } from './recorder'
import type { FeatureProps } from './types'

// Les notes vocales d'un nœud de réseau : devant la vanne, on parle plus vite
// qu'on n'écrit. Écouter reste possible en lecture seule.
export function VoiceNotes({ notes, canEdit }: { notes: NonNullable<FeatureProps['voiceNotes']>; canEdit: boolean }) {
  return (
    <Part title="Notes vocales" count={notes.list.length}>
      {canEdit && <Recorder url={notes.createUrl} />}
      {notes.list.length === 0 && <p className="ui-hint">Aucune note vocale : explique à voix haute comment s’en servir, pour la personne qui passera après toi.</p>}
      <ul className="ui-ms-list">
        {notes.list.map((note) => (
          <li key={note.id}>
            <div className="ui-ms-line">
              <div>
                <b title={note.at}>{note.date}</b>
                <small>{[note.author, note.duration !== null && minutes(note.duration)].filter(Boolean).join(' · ')}</small>
              </div>
              <a href={note.audioUrl} download>
                Télécharger
              </a>
              {canEdit && <Remove label="Supprimer" question={`Supprimer la note vocale du ${note.date} ?`} url={note.url} />}
            </div>
            <audio controls preload="none" src={note.audioUrl} aria-label={`Note vocale du ${note.date}`} />
            {note.body && <Prose text={note.body} />}
          </li>
        ))}
      </ul>
    </Part>
  )
}

function Recorder({ url }: { url: string }) {
  const voice = useRecorder()
  const [body, setBody] = useState('')
  const { errors, busy, run } = useGesture()

  function discard() {
    voice.discard()
    setBody('')
  }

  async function save() {
    if (!voice.recording) return
    const data = new FormData()
    data.set('map_note[audio]', voice.recording.file)
    data.set('map_note[body]', body)
    if (voice.recording.seconds !== null) data.set('map_note[duration_seconds]', voice.recording.seconds.toFixed(1))
    if (await run(url, 'post', data)) discard()
  }

  return (
    <div className="ui-ms-box">
      {voice.recording ? (
        <form
          onSubmit={(event) => {
            event.preventDefault()
            void save()
          }}
        >
          <audio controls src={voice.recording.url} aria-label="Réécouter avant d’enregistrer" />
          <TextField label="Légende" hideLabel maxLength={500} value={body} placeholder="Légende (facultatif) : vanne principale, fuite…" onChange={(event) => setBody(event.target.value)} />
          <div className="ui-ms-acts">
            <Button small type="submit" variant="primary" loading={busy}>
              Enregistrer la note
            </Button>
            <Button small variant="ghost" onClick={discard}>
              Recommencer
            </Button>
          </div>
        </form>
      ) : voice.elapsed !== null ? (
        <div className="ui-ms-rec">
          <i aria-hidden="true" />
          <b>{minutes(voice.elapsed)}</b>
          <span role="status">Enregistrement…</span>
          <Button small variant="danger" onClick={voice.stop}>
            Arrêter
          </Button>
        </div>
      ) : (
        <>
          {voice.supported && <Button onClick={() => void voice.start()}>Enregistrer une note vocale</Button>}
          {voice.fallback && <FileField label="Joindre un mémo audio" accept="audio/*" onFiles={(files) => files[0] && voice.pick(files[0])} />}
        </>
      )}
      <Errors errors={voice.error ? [voice.error] : errors} />
    </div>
  )
}
