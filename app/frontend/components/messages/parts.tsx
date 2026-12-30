import type { ReactNode } from 'react'

import { Icon } from '../ui'
import type { IconName } from '../ui/glyphs'
import { store } from './store'
import type { Conversation, Person } from './types'

// Les petits morceaux de la messagerie, partagés par ses écrans.
export function Face({ person, small = false }: { person: Person; small?: boolean }) {
  const classes = `mg-av${small ? ' mg-s' : ''}`
  if (person.photo) return <img className={classes} src={person.photo} alt="" />
  return (
    <i className={`${classes} ui-av-${person.tone}`} aria-hidden="true">
      {person.initials}
    </i>
  )
}

// Une personne, deux visages, un dièse ou un cadenas.
export function ConvIcon({ conv }: { conv: Conversation }) {
  if (conv.kind !== 'ping') return <Icon name={conv.kind === 'private' ? 'lock' : 'hash'} size={18} />
  const others = store.others(conv)
  if (others.length < 2) return <Face person={others[0] ?? store.person(null)} small />
  return (
    <span className="mg-pair">
      {others.slice(0, 2).map((person) => (
        <Face key={person.id} person={person} small />
      ))}
    </span>
  )
}

export function Tool({ icon, label, onClick, className = '', pressed }: { icon: IconName; label: string; onClick: () => void; className?: string; pressed?: boolean }) {
  return (
    <button type="button" className={`mg-ib ${pressed ? 'mg-on ' : ''}${className}`.trim()} aria-label={label} title={label} aria-pressed={pressed} onClick={onClick}>
      <Icon name={icon} />
    </button>
  )
}

export function Void({ title, children }: { title: string; children?: ReactNode }) {
  return (
    <div className="mg-void">
      <h3>{title}</h3>
      {children}
    </div>
  )
}

// Les droits d'une personne, sous son nom.
export const rolesOf = (person: Person) => (person.active ? store.roles.filter((role) => person.roles.includes(role.key)).map((role) => role.label).join(', ') : 'Compte fermé')

export const isTouch = () => store.phone && !!window.matchMedia?.('(pointer: coarse)').matches
