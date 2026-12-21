// Les choix d'une cellule, partagés par la grille et la fiche d'une ligne :
// une option d'une liste, des personnes, un chapitre du Guide ou une adresse.
import { useState } from 'react'

import { fold } from '../../utils/fold'
import { Avatar } from '../ui'
import { BOOK_ICON, GLOBE_ICON, PLUS_ICON } from './columns'
import { freePerson, isUrl } from './format'
import { Glyph } from './Glyph'
import type { ChoiceOption, GuidePageLink, Person, PersonValue } from './types'

const Check = () => (
  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#00744b" strokeWidth="2.5" aria-hidden="true">
    <path d="M5 12l5 5L20 7" />
  </svg>
)

export function ChoicePicker({
  options,
  value,
  onPick,
  onAddOption,
  onClear,
}: {
  options: ChoiceOption[]
  value: string
  onPick: (label: string) => void
  onAddOption?: (label: string) => void
  onClear: () => void
}) {
  const [draft, setDraft] = useState('')
  const shown = options.filter((option) => fold(option.label).includes(fold(draft)))
  return (
    <>
      <div className="gt-lbl">Choisir</div>
      {onAddOption && (
        <div className="gt-pop-in">
          <input
            className="ui-input gt-inp-s"
            placeholder="Chercher, ou nouvelle option puis Entrée"
            value={draft}
            autoFocus
            aria-label="Chercher ou ajouter une option"
            onChange={(event) => setDraft(event.target.value)}
            onKeyDown={(event) => {
              if (event.key !== 'Enter') return
              event.preventDefault()
              const label = draft.trim()
              if (!label) return
              const known = options.find((option) => fold(option.label) === fold(label))
              if (known) onPick(known.label)
              else onAddOption(label)
            }}
          />
        </div>
      )}
      <div className="gt-pop-list">
        {shown.map((option) => (
          <button key={option.label} type="button" className="gt-opt" onClick={() => onPick(option.label)}>
            <span className={`gt-chip gt-t-${option.tint}`}>{option.label}</span>
            <span className="gt-grow" />
            {option.label === value && <Check />}
          </button>
        ))}
        {shown.length === 0 && <p className="gt-pop-empty">{draft ? 'Entrée pour l’ajouter.' : 'Pas encore d’option.'}</p>}
      </div>
      <button type="button" className="gt-opt gt-opt-muted" onClick={onClear}>
        Vider la cellule
      </button>
    </>
  )
}

export function PeoplePick({
  people,
  value,
  onToggle,
  onDone,
  autoFocus = true,
}: {
  people: Person[]
  value: PersonValue[]
  onToggle: (person: PersonValue) => void
  onDone?: () => void
  autoFocus?: boolean
}) {
  const [query, setQuery] = useState('')
  const free = value.filter((item): item is string => typeof item === 'string')
  const shown = people
    .filter((person) => (person.active || value.includes(person.id)) && fold(person.name).includes(fold(query)))
    .sort((a, b) => a.name.localeCompare(b.name, 'fr', { sensitivity: 'base' }))
  return (
    <>
      <div className="gt-lbl">Qui ?</div>
      <div className="gt-pop-in">
        <input
          className="ui-input gt-inp-s"
          placeholder="Chercher une personne"
          value={query}
          autoFocus={autoFocus}
          aria-label="Chercher une personne"
          onChange={(event) => setQuery(event.target.value)}
        />
      </div>
      <div className="gt-pop-list">
        {free.map((name) => (
          <button key={name} type="button" className="gt-opt" aria-pressed="true" onClick={() => onToggle(name)}>
            <Avatar person={freePerson(name)} small />
            <span className="gt-tx">{name}</span>
            <span className="gt-sub">hors Claudy</span>
            <span className="gt-grow" />
            <Check />
          </button>
        ))}
        {shown.map((person) => {
          const active = value.includes(person.id)
          return (
            <button key={person.id} type="button" className="gt-opt" aria-pressed={active} onClick={() => onToggle(person.id)}>
              <Avatar person={person} small />
              <span className="gt-tx">{person.name}</span>
              <span className="gt-grow" />
              {active && <Check />}
            </button>
          )
        })}
        {shown.length === 0 && free.length === 0 && <p className="gt-pop-empty">Personne ne correspond.</p>}
      </div>
      {onDone && (
        <div className="gt-pop-in">
          <button type="button" className="ui-btn ui-btn-p ui-btn-s gt-full" onClick={onDone}>
            Terminé
          </button>
        </div>
      )}
    </>
  )
}

// Un chapitre du Guide (choisi, ou créé « à écrire »), ou une adresse web.
export function LinkPick({
  pages,
  canCreate,
  onPick,
  onCreate,
  onClear,
  autoFocus = true,
}: {
  autoFocus?: boolean
  pages: GuidePageLink[]
  canCreate: boolean
  onPick: (value: string) => void
  onCreate: (title: string) => void
  onClear?: () => void
}) {
  const [draft, setDraft] = useState('')
  const query = fold(draft.trim())
  const matches = (query ? pages.filter((page) => fold(page.title).includes(query)) : pages).slice(0, 6)
  const exact = pages.some((page) => fold(page.title) === query)
  const url = isUrl(draft)
  const submit = () => {
    if (url) onPick(draft.trim())
    else if (matches[0] && (exact || !canCreate)) onPick(`guide:${matches[0].id}`)
    else if (draft.trim() && canCreate) onCreate(draft.trim())
  }
  return (
    <>
      <div className="gt-lbl">Chapitre du Guide ou adresse web</div>
      <div className="gt-pop-in">
        <input
          className="ui-input gt-inp-s"
          placeholder="Chercher ou nommer un chapitre"
          value={draft}
          autoFocus={autoFocus}
          aria-label="Chercher un chapitre du Guide"
          onChange={(event) => setDraft(event.target.value)}
          onKeyDown={(event) => {
            if (event.key === 'Enter') {
              event.preventDefault()
              submit()
            }
          }}
        />
      </div>
      <div className="gt-pop-list">
        {url && (
          <button type="button" className="gt-opt" onClick={() => onPick(draft.trim())}>
            <Glyph d={GLOBE_ICON} />
            <span className="gt-col">
              <span className="gt-tx">Utiliser cette adresse</span>
              <span className="gt-sub gt-tx">{draft.trim()}</span>
            </span>
          </button>
        )}
        {!url &&
          matches.map((page) => (
            <button key={page.id} type="button" className="gt-opt" onClick={() => onPick(`guide:${page.id}`)}>
              <Glyph d={BOOK_ICON} />
              <span className="gt-col">
                <span className="gt-tx">{page.title}</span>
                <span className="gt-sub gt-tx">
                  {page.empty ? 'À écrire · ' : ''}
                  {page.section}
                </span>
              </span>
            </button>
          ))}
        {!url && draft.trim() && !exact && canCreate && (
          <button type="button" className="gt-opt gt-opt-strong" onClick={() => onCreate(draft.trim())}>
            <Glyph d={PLUS_ICON} />
            <span className="gt-col">
              <span className="gt-tx">Créer le chapitre « {draft.trim()} »</span>
              <span className="gt-sub">Vide, dans cette section : à écrire plus tard</span>
            </span>
          </button>
        )}
        {!url && matches.length === 0 && !canCreate && <p className="gt-pop-empty">Aucun chapitre ne correspond.</p>}
      </div>
      {onClear && (
        <button type="button" className="gt-opt gt-opt-muted" onClick={onClear}>
          Vider la cellule
        </button>
      )}
    </>
  )
}
