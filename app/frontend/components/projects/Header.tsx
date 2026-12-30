// En tête d'un projet : ce que c'est, qui le porte, et où on en est.
import { Link, router } from '@inertiajs/react'
import { useState, type FormEvent } from 'react'

import { ActionButton, AvatarStack, Button, Confirm, Menu, Status, TextArea, type MenuItem } from '../ui'
import type { Space } from './types'
import { useSend } from './useSend'
import { authorName, namesOf } from './words'

export function Header({ project, point, pointing, empty, urls }: Pick<Space, 'project' | 'point' | 'pointing' | 'urls'> & { empty: boolean }) {
  const [deleting, setDeleting] = useState(false)
  const { busy, send } = useSend()
  const { carriers, team, due, status } = project
  const mine = carriers.some(({ me }) => me)
  const menu: MenuItem[] = [
    { label: 'Modifier le projet', icon: 'pencil', href: urls.edit },
    ...(mine && carriers.length > 1 ? [{ label: 'Ne plus le porter', icon: 'x' as const, onSelect: () => void send('delete', urls.carrier) }] : []),
    { label: 'Supprimer le projet', icon: 'trash', danger: true, onSelect: () => setDeleting(true) },
  ]

  return (
    <header className="pj-h">
      <div className="pj-h-top">
        <nav aria-label="Fil d’Ariane">
          <ol className="ui-crumbs">
            <li>
              <Link href={urls.index}>Projets</Link>
            </li>
            <li>{team ? <Link href={team.url}>{team.name}</Link> : <Link href={urls.edit}>Choisir son pôle</Link>}</li>
          </ol>
        </nav>
        <Menu label="Autres gestes sur le projet" items={menu} />
      </div>
      <h1 className="ui-h1">{project.name}</h1>
      <div className="pj-meta">
        {status && <Status {...status} />}
        <AvatarStack people={carriers} small />
        {carriers.length > 0 ? <span>Porté par {namesOf(carriers)}</span> : <span>Personne ne le porte encore</span>}
        {!mine && (
          <ActionButton variant="ghost" small href={urls.carrier}>
            {carriers.length > 0 ? 'Le porter aussi' : 'Le porter'}
          </ActionButton>
        )}
        {due && (due.late ? <Status kind="no" label={`Prévu pour le ${due.label}`} /> : <span>Pour le {due.label}</span>)}
      </div>
      <Point point={point} pointing={pointing} empty={empty} url={urls.points} />
      <Confirm
        open={deleting}
        title={`Supprimer « ${project.name} » ?`}
        confirmLabel="Supprimer le projet"
        danger
        busy={busy}
        onConfirm={() => router.delete(urls.show)}
        onCancel={() => setDeleting(false)}
      >
        Ses tâches, ses discussions et ses notes partent avec lui. Ses fichiers restent dans la section Documents.
      </Confirm>
    </header>
  )
}

// « Où on en est », en deux phrases qu'on remplace quand ça bouge.
function Point({ point, pointing, empty, url }: Pick<Space, 'point' | 'pointing'> & { empty: boolean; url: string }) {
  const [editing, setEditing] = useState(pointing)
  const [body, setBody] = useState('')
  const { busy, send } = useSend()

  const submit = async (event: FormEvent) => {
    event.preventDefault()
    if (body.trim() && (await send('post', url, { point: { body } }))) {
      setEditing(false)
      setBody('')
    }
  }

  if (editing) {
    return (
      <form className="pj-point" onSubmit={submit}>
        {point.body && <p className="pj-point-was">{point.body}</p>}
        <TextArea label="Où on en est, en deux phrases" rows={2} autoFocus value={body} onChange={(event) => setBody(event.target.value)} />
        <div className="pj-acts">
          <Button type="submit" small variant="primary" loading={busy} disabled={!busy && !body.trim()}>
            Partager
          </Button>
          <Button small onClick={() => setEditing(false)}>
            Annuler
          </Button>
        </div>
      </form>
    )
  }

  const change = (label: string) => (
    <button type="button" className="pj-lnk" onClick={() => setEditing(true)}>
      {label}
    </button>
  )
  return (
    <div className="pj-point">
      {point.body && <p className="pj-point-t">{point.body}</p>}
      <p className="pj-when">
        {point.author && (
          <span>
            {authorName(point.author)}, {point.at}
          </span>
        )}
        {point.stale && <Status kind="wait" label={point.stale} />}
        {point.body || point.stale ? change('Faire le point') : !empty && change('Dire où on en est')}
      </p>
    </div>
  )
}
