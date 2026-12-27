import { useId, useState } from 'react'

import { Badge, Button, Icon, Notice, Skeleton } from '../../ui'
import { explain, request } from './api'
import { Errors } from './parts'

type Proposal = { name: string; latinName: string; family: string | null; detail: string; speciesId: number | null; known: boolean; percent: number }
type Identification = { hesitant: boolean; proposals: Proposal[]; photos: { signedId: string; name: string }[] }

export type Botany = { name: string; latinName: string; family: string | null; speciesId: number | null }

const MOST = 5

// « Quelle est cette plante ? » Pl@ntNet propose, la personne tranche : « C'est
// elle » remplit l'espèce. Rien ne s'enregistre avant le bouton de la fiche.
export function PlantIdentify({ url, onAccept, onAttach }: { url: string | null; onAccept: (species: Botany) => void; onAttach: (signedIds: string[]) => void }) {
  const id = useId()
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [found, setFound] = useState<Identification | null>(null)
  const [refused, setRefused] = useState<string[]>([])
  const [chosen, setChosen] = useState<string | null>(null)
  const [kept, setKept] = useState<string[]>([])

  if (!url) return <p className="ui-hint">Identification par photo indisponible : clé Pl@ntNet absente.</p>

  function keep(ids: string[]) {
    setKept(ids)
    onAttach(ids)
  }

  async function identify(files: File[]) {
    if (!url || files.length === 0) return
    setBusy(true)
    setError(null)
    setFound(null)
    setRefused([])
    setChosen(null)
    keep([])
    const data = new FormData()
    files.slice(0, MOST).forEach((file) => data.append('photos[]', file))
    try {
      const { ok, body } = await request<Identification & { errors?: string[] }>(url, 'post', data)
      if (!ok) return setError(body.errors?.[0] ?? 'Pl@ntNet n’a pas répondu. Réessaie, ou écris l’espèce à la main.')
      setFound(body)
      keep(body.photos.map((photo) => photo.signedId))
    } catch (reason) {
      setError(explain(reason))
    } finally {
      setBusy(false)
    }
  }

  const left = found?.proposals.filter((proposal) => !refused.includes(proposal.latinName) && (!chosen || proposal.latinName === chosen)) ?? []

  return (
    <div className="ui-ms-pick">
      <label className="ui-ms-add" htmlFor={id} aria-disabled={busy || undefined}>
        <Icon name="search" size={16} />
        {busy ? 'Pl@ntNet regarde les photos…' : 'Identifier l’espèce par photo'}
        <input
          id={id}
          type="file"
          accept="image/jpeg,image/png"
          multiple
          className="ui-sr"
          disabled={busy}
          onChange={(event) => {
            void identify(Array.from(event.target.files ?? []))
            event.target.value = ''
          }}
        />
      </label>
      {!found && !busy && <p className="ui-hint">Jusqu’à 5 photos du même individu : feuille, fleur, fruit, écorce.</p>}
      {busy && <Skeleton lines={2} label="Identification en cours" />}
      <Errors errors={error ? [error] : []} />
      {found && (
        <div aria-live="polite" className="ui-ms-stack">
          {found.hesitant && !chosen && left.length > 0 && <Notice tone="todo">Pl@ntNet hésite : vérifie bien avant de valider.</Notice>}
          <ul className="ui-ms-guess">
            {left.map((proposal) => (
              <li key={proposal.latinName} className={chosen ? 'is-chosen' : undefined}>
                <div>
                  <b>{proposal.name}</b>
                  <small>
                    <i>{proposal.latinName}</i>
                    {proposal.detail && ` · ${proposal.detail}`}
                  </small>
                  <Badge tone={proposal.known ? 'teal' : 'neutral'}>{proposal.known ? 'Au catalogue' : 'Nouvelle espèce'}</Badge>
                </div>
                <span title="Ce que Pl@ntNet en pense">{proposal.percent} %</span>
                <p className="ui-ms-acts">
                  {chosen ? (
                    <Button small variant="ghost" onClick={() => setChosen(null)}>
                      Changer
                    </Button>
                  ) : (
                    <>
                      <Button
                        small
                        icon="check"
                        onClick={() => {
                          setChosen(proposal.latinName)
                          onAccept(proposal)
                        }}
                      >
                        C’est elle
                      </Button>
                      <Button small variant="ghost" onClick={() => setRefused([...refused, proposal.latinName])}>
                        Non
                      </Button>
                    </>
                  )}
                </p>
              </li>
            ))}
          </ul>
          {left.length === 0 && (
            <p className="ui-hint">
              {found.proposals.length === 0
                ? 'Pl@ntNet ne reconnaît pas cette plante. Essaie avec une photo plus nette de la feuille ou de la fleur, ou écris l’espèce à la main.'
                : 'Aucune des propositions ne convient : reprends une photo, ou écris l’espèce à la main.'}
            </p>
          )}
          {found.photos.map((photo) => (
            <label key={photo.signedId} className="ui-map-box">
              <input
                type="checkbox"
                className="ui-map-check"
                checked={kept.includes(photo.signedId)}
                onChange={(event) => keep(event.target.checked ? [...kept, photo.signedId] : kept.filter((other) => other !== photo.signedId))}
              />
              <span>{`Joindre à la fiche : ${photo.name}`}</span>
            </label>
          ))}
          <p className="ui-hint">Identification : Pl@ntNet</p>
        </div>
      )}
    </div>
  )
}
