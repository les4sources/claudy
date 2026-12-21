// Le porteur d'un point, choisi d'un clic (Michael 2026-12-17) : « porté
// par … » est un bouton qui ouvre la liste des personnes, cherchable sans
// casse ni accents ; un choix enregistre tout de suite.
import { router } from '@inertiajs/react'
import { useEffect, useId, useMemo, useRef, useState } from 'react'

import { fold } from '../../utils/fold'
import { shortName } from '../../utils/short_name'
import { Avatar } from '../ui'
import type { Person, Point } from './types'

export function CarrierPicker({ point, people, className }: { point: Point; people: Person[]; className?: string }) {
  const [open, setOpen] = useState(false)
  const [query, setQuery] = useState('')
  const root = useRef<HTMLDivElement>(null)
  const search = useRef<HTMLInputElement>(null)
  const id = useId()

  useEffect(() => {
    if (!open) return
    search.current?.focus()
    const close = (event: MouseEvent) => {
      if (!root.current?.contains(event.target as Node)) setOpen(false)
    }
    const escape = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setOpen(false)
    }
    document.addEventListener('mousedown', close)
    document.addEventListener('keydown', escape)
    return () => {
      document.removeEventListener('mousedown', close)
      document.removeEventListener('keydown', escape)
    }
  }, [open])

  const visible = useMemo(() => {
    const needle = fold(query.trim())
    return needle ? people.filter((person) => fold(person.name).includes(needle)) : people
  }, [people, query])

  const choose = (carrierId: number | null) => {
    setOpen(false)
    setQuery('')
    if (carrierId === (point.carrier?.id ?? null)) return
    router.patch(
      point.urls.update,
      { agenda_item: { carrier_id: carrierId ?? '' } },
      { preserveScroll: true, preserveState: true },
    )
  }

  return (
    <div className={['gm-carrier', className].filter(Boolean).join(' ')} ref={root}>
      <button
        type="button"
        className="gm-carrier-btn"
        aria-haspopup="listbox"
        aria-expanded={open}
        aria-controls={id}
        title={point.carrier ? `${point.carrier.name} · choisir qui porte ce point` : 'Choisir qui porte ce point'}
        onClick={() => setOpen(!open)}
      >
        {point.carrier ? (
          <Avatar person={point.carrier} small />
        ) : (
          <span className="ui-av ui-av-s gm-av-none" aria-hidden="true">
            ?
          </span>
        )}
        {point.carrier ? `porté par ${shortName(point.carrier, people)}` : 'Qui le porte ?'}
      </button>
      {open && (
        <div className="gm-menu-list gm-carrier-list" id={id}>
          <input
            ref={search}
            className="ui-input gm-carrier-q"
            type="search"
            placeholder="Chercher une personne…"
            aria-label="Chercher qui porte ce point"
            value={query}
            onChange={(event) => setQuery(event.target.value)}
            onKeyDown={(event) => {
              if (event.key === 'Enter' && visible.length > 0) {
                event.preventDefault()
                choose(visible[0].id)
              }
            }}
          />
          <div role="listbox" aria-label="Qui porte ce point" className="gm-carrier-opts">
            {visible.map((person) => (
              <button
                key={person.id}
                type="button"
                role="option"
                title={person.name}
                aria-label={person.name}
                aria-selected={person.id === point.carrier?.id}
                className="gm-menu-i gm-carrier-opt"
                onClick={() => choose(person.id)}
              >
                <Avatar person={person} small />
                {shortName(person, people)}
              </button>
            ))}
            {visible.length === 0 && <p className="gm-muted gm-small gm-carrier-none">Personne à ce nom.</p>}
            {point.carrier && !query && (
              <button type="button" className="gm-menu-i gm-carrier-opt is-clear" onClick={() => choose(null)}>
                Personne ne le porte
              </button>
            )}
          </div>
        </div>
      )}
    </div>
  )
}
