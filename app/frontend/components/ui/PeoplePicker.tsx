import { useMemo, useState } from 'react'

import { fold } from '../../utils/fold'
import { Avatar, type AvatarPerson } from './Avatar'

type Pickable = AvatarPerson & { id: number | null }

// Choisir une ou plusieurs personnes : des pastilles avec avatar, cherchables
// (sans casse ni accents) dès qu'il y en a beaucoup. Jamais de <select> nu.
export function PeoplePicker({
  people,
  selected,
  onChange,
  multiple = false,
  label,
}: {
  people: Pickable[]
  selected: number[]
  onChange: (ids: number[]) => void
  multiple?: boolean
  label: string
}) {
  const [query, setQuery] = useState('')
  const visible = useMemo(() => {
    const needle = fold(query.trim())
    const matching = needle ? people.filter((person) => fold(person.name).includes(needle)) : people
    // Les personnes choisies restent toujours visibles.
    return [...people.filter((p) => p.id !== null && selected.includes(p.id) && !matching.includes(p)), ...matching]
  }, [people, query, selected])

  const toggle = (id: number) => {
    if (selected.includes(id)) onChange(selected.filter((other) => other !== id))
    else onChange(multiple ? [...selected, id] : [id])
  }

  return (
    <fieldset className="gm-picker">
      <legend className="gm-label">{label}</legend>
      {people.length > 8 && (
        <input
          className="ui-input gm-picker-q"
          type="search"
          placeholder="Chercher une personne…"
          aria-label={`${label} : chercher`}
          value={query}
          onChange={(event) => setQuery(event.target.value)}
        />
      )}
      <div className="gm-picker-list">
        {visible.slice(0, 24).map((person) =>
          person.id === null ? null : (
            <button
              key={person.id}
              type="button"
              className="gm-chip"
              aria-pressed={selected.includes(person.id)}
              onClick={() => toggle(person.id as number)}
            >
              <Avatar person={person} small />
              {person.name}
            </button>
          ),
        )}
      </div>
    </fieldset>
  )
}
