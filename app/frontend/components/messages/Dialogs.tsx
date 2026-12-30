import { useState, type ReactNode } from 'react'

import { Icon } from '../ui'
import { Overlay } from '../ui/Dialog'
import { QUICK_TOUCH } from './emoji'
import { fold, plural } from './format'
import { Lightbox } from './Lightbox'
import { Face, rolesOf, Tool } from './parts'
import { EmojiPicker, MessageMenu } from './Pop'
import { store, useStore, type Modal } from './store'
import type { Conversation } from './types'

const close = () => store.show(null)

// Les fenêtres de la messagerie, une à la fois. Au téléphone, elles montent du
// bas de l'écran.
export function Modals() {
  const { modal, phone } = useStore()
  if (!modal) return null
  return (
    <Overlay key={modal.kind} label={LABELS[modal.kind]} className={`mg-modal${phone ? ' mg-phone' : ''}`} onClose={close}>
      <Content modal={modal} />
    </Overlay>
  )
}

const LABELS: Record<Modal['kind'], string> = { ping: 'Écrire à quelqu’un', channel: 'Canal', sheet: 'Gestes sur le message', emoji: 'Choisir un emoji', link: 'Ajouter un lien', look: 'Aperçu' }

function Content({ modal }: { modal: Modal }) {
  switch (modal.kind) {
    case 'ping':
      return <NewPing />
    case 'channel':
      return <ChannelForm conv={modal.conversation} />
    case 'link':
      return <LinkForm {...modal} />
    case 'look':
      return <Lightbox message={modal.message} index={modal.index} />
    case 'emoji':
      return (
        <div className="mg-sheet">
          <EmojiPicker
            onPick={(emoji) => {
              close()
              modal.done(emoji)
            }}
          />
        </div>
      )
    case 'sheet':
      return <Sheet id={modal.message} thread={modal.thread} />
  }
}

function Sheet({ id, thread }: { id: number; thread: boolean }) {
  const react = (emoji: string) => {
    close()
    store.react(id, emoji)
  }
  return (
    <div className="mg-sheet">
      <div className="mg-qk">
        {QUICK_TOUCH.map((emoji) => (
          <button key={emoji} type="button" aria-label={`Réagir ${emoji}`} onClick={() => react(emoji)}>
            {emoji}
          </button>
        ))}
        <button type="button" aria-label="Autre emoji" onClick={() => store.show({ kind: 'emoji', done: (emoji) => store.react(id, emoji, 'add') })}>
          <Icon name="react" size={22} />
        </button>
      </div>
      <MessageMenu id={id} thread={thread} full />
    </div>
  )
}

function Frame({ title, foot, onSubmit, children }: { title: string; foot: ReactNode; onSubmit: () => void; children: ReactNode }) {
  return (
    <form
      className="mg-dlg"
      onSubmit={(event) => {
        event.preventDefault()
        onSubmit()
      }}
    >
      <header>
        <h2>{title}</h2>
        <Tool icon="x" label="Fermer" onClick={close} />
      </header>
      <div className="mg-bd">{children}</div>
      <footer>{foot}</footer>
    </form>
  )
}

function People({ picked, onPick, focus = false }: { picked: number[]; onPick: (picked: number[]) => void; focus?: boolean }) {
  const [query, setQuery] = useState('')
  const people = [...store.people.values()].filter((person) => person.active && person.id !== store.me && fold(`${person.name} ${rolesOf(person)}`).includes(fold(query.trim())))
  return (
    <>
      <div>
        <label className="mg-l" htmlFor="mg-who">
          Avec qui
        </label>
        <input id="mg-who" className="mg-fld" type="search" data-autofocus={focus && !store.phone ? '' : undefined} placeholder="Un prénom ou un rôle" autoComplete="off" value={query} onChange={(event) => setQuery(event.target.value)} onKeyDown={(event) => event.key === 'Enter' && event.preventDefault()} />
      </div>
      <div>
        {people.map((person) => {
          const on = picked.includes(person.id)
          return (
            <button key={person.id} type="button" className="mg-pp" role="checkbox" aria-checked={on} onClick={() => onPick(on ? picked.filter((id) => id !== person.id) : [...picked, person.id])}>
              <Face person={person} />
              <span>
                <b>{person.name}</b>
                <small>{rolesOf(person)}</small>
              </span>
              <span className="mg-ck">
                <Icon name="check" size={14} />
              </span>
            </button>
          )
        })}
        {people.length === 0 && <p className="mg-h">Personne à ce nom.</p>}
      </div>
    </>
  )
}

function NewPing() {
  const [picked, setPicked] = useState<number[]>([])
  const names = picked.map((id) => store.person(id).name)
  return (
    <Frame
      title="Écrire à quelqu’un"
      onSubmit={() => {
        close()
        void store.pingWith(picked)
      }}
      foot={
        <button type="submit" className="mg-btn mg-p" disabled={picked.length === 0}>
          {names.length === 0 ? 'Choisis au moins une personne' : `Écrire à ${names.length > 2 ? plural(names.length, 'personne') : names.join(' et ')}`}
        </button>
      }
    >
      <People picked={picked} onPick={setPicked} focus />
    </Frame>
  )
}

function ChannelForm({ conv }: { conv?: Conversation }) {
  const [name, setName] = useState(conv?.name ?? '')
  const [about, setAbout] = useState(conv?.about ?? '')
  const [kind, setKind] = useState<'channel' | 'private'>(conv?.kind === 'private' ? 'private' : 'channel')
  const [roles, setRoles] = useState(conv?.kind === 'channel' ? conv.roles : ['sourcier'])
  const [picked, setPicked] = useState(conv?.kind === 'private' ? conv.people.filter((id) => id !== store.me) : [])
  const [busy, setBusy] = useState(false)
  const reached = kind === 'channel' ? [...store.people.values()].filter((person) => person.active && person.id !== store.me && person.roles.some((role) => roles.includes(role))) : picked.map((id) => store.person(id))
  const choice = (value: 'channel' | 'private', icon: 'hash' | 'lock', label: string, hint: string) => (
    <button type="button" role="radio" aria-checked={kind === value} onClick={() => setKind(value)}>
      <b>
        <Icon name={icon} size={17} />
        {label}
      </b>
      <small>{hint}</small>
    </button>
  )
  return (
    <Frame
      title={conv ? 'Modifier le canal' : 'Créer un canal'}
      onSubmit={() => {
        setBusy(true)
        void store.saveChannel({ name: name.trim(), about: about.trim(), kind, roles: kind === 'channel' ? roles : [], people: kind === 'private' ? picked : [] }, conv).then((saved) => (saved ? close() : setBusy(false)))
      }}
      foot={
        <>
          <button type="submit" className="mg-btn mg-p" disabled={busy || !name.trim() || !(kind === 'channel' ? roles : picked).length}>
            {conv ? 'Enregistrer' : 'Créer le canal'}
          </button>
          <button type="button" className="mg-btn" onClick={close}>
            Annuler
          </button>
        </>
      }
    >
      <div>
        <label className="mg-l" htmlFor="mg-name">
          Nom
        </label>
        <input id="mg-name" className="mg-fld" data-autofocus={store.phone ? undefined : ''} maxLength={60} placeholder="Pôle jardin" autoComplete="off" value={name} onChange={(event) => setName(event.target.value)} />
      </div>
      <div>
        <label className="mg-l" htmlFor="mg-about">
          À quoi il sert (facultatif)
        </label>
        <input id="mg-about" className="mg-fld" maxLength={140} placeholder="Semis, récoltes et arrosage" autoComplete="off" value={about} onChange={(event) => setAbout(event.target.value)} />
      </div>
      <div>
        <span className="mg-l" id="mg-kind">
          Qui peut y accéder
        </span>
        <div className="mg-kind" role="radiogroup" aria-labelledby="mg-kind">
          {choice('channel', 'hash', 'Par rôle', 'Toute personne qui porte ce rôle, aujourd’hui ou plus tard.')}
          {choice('private', 'lock', 'Privé', 'Seulement les personnes que tu choisis.')}
        </div>
      </div>
      {kind === 'channel' ? (
        <div className="mg-chips" role="group" aria-label="Rôles">
          {store.roles.map(({ key, group }) => (
            <button key={key} type="button" className="mg-chip" aria-pressed={roles.includes(key)} onClick={() => setRoles(roles.includes(key) ? roles.filter((role) => role !== key) : [...roles, key])}>
              {group}
            </button>
          ))}
        </div>
      ) : (
        <People picked={picked} onPick={setPicked} />
      )}
      <div className="mg-sum" role="status">
        <Icon name={kind === 'channel' ? 'users' : 'lock'} size={19} />
        <span>{reached.length ? `Toi et ${plural(reached.length, 'personne')} : ${reached.map((person) => person.name).join(', ')}.` : 'Toi seul·e pour l’instant.'}</span>
      </div>
    </Frame>
  )
}

function LinkForm({ text: first, href, done }: { text: string; href: string; done: (text: string, href: string) => void }) {
  const [address, setAddress] = useState(href)
  const [text, setText] = useState(first)
  const save = () => {
    const typed = address.trim()
    if (!typed) return
    close()
    done(text.trim(), /^(https?:|mailto:)/i.test(typed) ? typed : `${/^\S+@\S+$/.test(typed) ? 'mailto:' : 'https://'}${typed}`)
  }
  return (
    <Frame
      title="Ajouter un lien"
      onSubmit={save}
      foot={
        <button type="submit" className="mg-btn mg-p">
          Ajouter
        </button>
      }
    >
      <div>
        <label className="mg-l" htmlFor="mg-url">
          Adresse
        </label>
        <input id="mg-url" className="mg-fld" data-autofocus="" inputMode="url" placeholder="les4sources.be" autoComplete="off" value={address} onChange={(event) => setAddress(event.target.value)} />
      </div>
      <div>
        <label className="mg-l" htmlFor="mg-text">
          Texte à afficher
        </label>
        <input id="mg-text" className="mg-fld" autoComplete="off" value={text} onChange={(event) => setText(event.target.value)} />
      </div>
    </Frame>
  )
}
