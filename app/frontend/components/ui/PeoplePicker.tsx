import { useMemo, useState } from 'react'

import { fold } from '../../utils/fold'
import { shortName } from '../../utils/short_name'
import { Avatar, type AvatarPerson } from './Avatar'
import { useMarkChanged } from './unsaved'

type Pickable = AvatarPerson & { id: number | null }

// Choisir une ou plusieurs personnes : des pastilles avec avatar, cherchables
// (sans casse ni accents) dès qu'il y en a beaucoup. Jamais de <select> nu.
// Seul le prénom s'écrit ; le nom entier se cherche et se lit au survol.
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
  const markChanged = useMarkChanged()
  const [query, setQuery] = useState('')
  const visible = useMemo(() => {
    const needle = fold(query.trim())
    const matching = needle ? people.filter((person) => fold(person.name).includes(needle)) : people
    // Les personnes choisies restent toujours visibles.
    return [...people.filter((p) => p.id !== null && selected.includes(p.id) && !matching.includes(p)), ...matching]
  }, [people, query, selected])

  const toggle = (id: number) => {
    markChanged()
    if (selected.includes(id)) onChange(selected.filter((other) => other !== id))
    else onChange(multiple ? [...selected, id] : [id])
  }

  return (
    <fieldset className="gm-picker">
      <legend className="ui-label">{label}</legend>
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
              title={person.name}
              aria-label={person.name}
              aria-pressed={selected.includes(person.id)}
              onClick={() => toggle(person.id as number)}
            >
              <Avatar person={person} small />
              {shortName(person, people)}
            </button>
          ),
        )}
      </div>
    </fieldset>
  )
}
