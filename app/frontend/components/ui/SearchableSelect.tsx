import { useEffect, useId, useLayoutEffect, useMemo, useRef, useState, type KeyboardEvent } from 'react'
import { createPortal } from 'react-dom'

import { fold } from '../../utils/fold'
import { overlayHost } from './overlay'
import { useMarkChanged } from './unsaved'

export type SelectOption = { value: string | number; label: string }

// La liste cherchable des écrans React : le pendant du contrôleur Stimulus
// `searchable-select` (« listes déroulantes = toujours cherchables », Michael
// 2026-09-30). Jamais de <select> nu dans un écran React : on passe par ici.
//
// Mêmes règles que la version Stimulus :
// - recherche sans casse ni accents (« epicerie » trouve « Épicerie ») ;
// - clavier : ↑ ↓ pour parcourir, Entrée pour choisir, Échap pour fermer ;
// - arriver dans le champ (Tab) n'ouvre rien et sélectionne le texte : on tape
//   par-dessus. La liste s'ouvre à la frappe, à une flèche ou au clic, sur le
//   choix en cours. Entrée ne choisit qu'après une frappe ou une flèche :
//   traverser un formulaire au clavier ne change jamais une valeur ;
// - le champ ne garde jamais un texte qui ne correspond à rien : en quittant,
//   il revient au libellé du choix en cours ;
// - `clearable` : vider le texte puis quitter remet le choix à vide ;
// - la liste est posée en `position: fixed` (dans un portail, voir
//   `overlayHost`) pour n'être jamais coupée par un bloc `overflow-hidden` ni
//   cachée derrière une fenêtre, et s'ouvre vers le haut quand la place manque
//   en dessous.
//
// `name` pose un champ caché : un <form> classique soumet alors la valeur,
// comme le <select> qu'il remplace.
export function SearchableSelect({
  label,
  options,
  value,
  onChange,
  name,
  placeholder = 'Chercher…',
  clearable = false,
  required = false,
  disabled = false,
  max = 50,
  hideLabel = false,
  hint,
  error,
  id: givenId,
}: {
  label: string
  options: SelectOption[]
  value: string | number | null | undefined
  onChange: (value: string) => void
  name?: string
  placeholder?: string
  clearable?: boolean
  required?: boolean
  disabled?: boolean
  max?: number
  hideLabel?: boolean
  hint?: string
  error?: string
  id?: string
}) {
  const markChanged = useMarkChanged()
  const autoId = useId()
  const id = givenId ?? autoId
  const listId = `${id}-list`
  const current = value === null || value === undefined ? '' : String(value)
  const entries = useMemo(
    () => options.map((option) => ({ value: String(option.value), label: option.label.trim(), key: fold(option.label).trim() })),
    [options],
  )
  const chosen = entries.find((entry) => entry.value === current && entry.value !== '')

  const [text, setText] = useState(chosen?.label ?? '')
  const [open, setOpen] = useState(false)
  const [active, setActive] = useState(-1)
  // Vrai dès qu'on a tapé ou parcouru la liste au clavier depuis l'ouverture.
  const picking = useRef(false)
  const input = useRef<HTMLInputElement>(null)
  const list = useRef<HTMLUListElement>(null)

  // Le choix change ailleurs (props) : le champ le montre.
  useEffect(() => {
    if (!open) setText(chosen?.label ?? '')
  }, [chosen?.label, open])

  // Tant qu'on n'a rien tapé d'autre que le choix en cours, toutes les options.
  const query = chosen && text === chosen.label ? '' : fold(text).trim()
  const visible = useMemo(
    () => entries.filter((entry) => entry.value !== '' && (query === '' || entry.key.includes(query))).slice(0, max),
    [entries, query, max],
  )

  const openList = () => {
    if (disabled) return
    picking.current = false
    setOpen(true)
    // Le choix en cours, sinon rien : la première option n'a rien de spécial.
    setActive(visible.findIndex((entry) => entry.value === current))
  }

  const close = () => {
    setOpen(false)
    setActive(-1)
    if (clearable && text.trim() === '' && current !== '') {
      onChange('')
      markChanged()
      setText('')
      return
    }
    setText(chosen?.label ?? '')
  }

  const choose = (entry: { value: string; label: string }) => {
    onChange(entry.value)
    if (entry.value !== current) markChanged()
    setText(entry.label)
    setOpen(false)
    setActive(-1)
  }

  const onKeyDown = (event: KeyboardEvent<HTMLInputElement>) => {
    if (event.key === 'ArrowDown' || event.key === 'ArrowUp') {
      event.preventDefault()
      if (!open) return openList()
      picking.current = true
      const step = event.key === 'ArrowDown' ? 1 : -1
      setActive((rank) => (rank < 0 && step < 0 ? visible.length - 1 : Math.min(Math.max(rank + step, 0), visible.length - 1)))
    } else if (event.key === 'Enter') {
      if (!open) return
      event.preventDefault()
      if (picking.current && active >= 0 && visible[active]) choose(visible[active])
      else close()
    } else if (event.key === 'Escape') {
      if (open) {
        event.preventDefault()
        close()
      }
    }
  }

  // Fermer au clic dehors (champ ET liste, qui vit dans un portail).
  useEffect(() => {
    if (!open) return
    const outside = (event: MouseEvent) => {
      const target = event.target as Node
      if (!input.current?.contains(target) && !list.current?.contains(target)) close()
    }
    document.addEventListener('mousedown', outside)
    return () => document.removeEventListener('mousedown', outside)
  })

  // La liste suit son champ (défilement de la page ou d'un bloc, redimension).
  useLayoutEffect(() => {
    if (!open) return
    const place = () => placeList(input.current, list.current)
    place()
    const follow = (event: Event) => {
      if (event.target !== list.current) place()
    }
    window.addEventListener('scroll', follow, { capture: true, passive: true })
    window.addEventListener('resize', place)
    return () => {
      window.removeEventListener('scroll', follow, { capture: true })
      window.removeEventListener('resize', place)
    }
  }, [open, visible.length])

  // L'option active reste visible dans la liste, sans faire défiler la page.
  useLayoutEffect(() => {
    const item = list.current?.children[active] as HTMLElement | undefined
    const box = list.current
    if (!item || !box) return
    if (item.offsetTop < box.scrollTop) box.scrollTop = item.offsetTop
    else if (item.offsetTop + item.offsetHeight > box.scrollTop + box.clientHeight)
      box.scrollTop = item.offsetTop + item.offsetHeight - box.clientHeight
  }, [active, open])

  const optionId = (rank: number) => `${id}-option-${rank}`

  return (
    <div className="ui-field">
      <label className={hideLabel ? 'ui-sr' : 'ui-label'} htmlFor={id}>
        {label}
      </label>
      <input
        ref={input}
        id={id}
        className="ui-input ui-select-input"
        type="text"
        role="combobox"
        autoComplete="off"
        autoCorrect="off"
        autoCapitalize="off"
        spellCheck={false}
        aria-expanded={open}
        aria-controls={listId}
        aria-autocomplete="list"
        aria-activedescendant={open && active >= 0 ? optionId(active) : undefined}
        aria-invalid={error ? true : undefined}
        aria-describedby={hint || error ? `${id}-help` : undefined}
        placeholder={placeholder}
        value={text}
        // Obligatoire = un choix retenu, pas un texte tapé : le champ n'est
        // rempli que par un choix (il revient au libellé en quittant).
        required={required}
        disabled={disabled}
        // Le texte sélectionné : la frappe remplace le libellé au lieu de
        // s'y glisser. Au clic, seulement quand on vient d'ouvrir : un second
        // clic pose le curseur, pour corriger une recherche.
        onFocus={(event) => event.currentTarget.select()}
        onClick={(event) => {
          if (open) return
          event.currentTarget.select()
          openList()
        }}
        onChange={(event) => {
          picking.current = true
          setText(event.target.value)
          setOpen(true)
          setActive(0)
        }}
        onKeyDown={onKeyDown}
        onBlur={(event) => {
          if (!list.current?.contains(event.relatedTarget as Node)) close()
        }}
      />
      {name && <input type="hidden" name={name} value={current} />}
      {(hint || error) && (
        <p id={`${id}-help`} className={error ? 'ui-error' : 'ui-hint'}>
          {error ?? hint}
        </p>
      )}
      {open &&
        createPortal(
          <ul ref={list} id={listId} role="listbox" aria-label={label} className="ui-select-list">
            {visible.length === 0 ? (
              <li className="ui-select-none">Aucun résultat</li>
            ) : (
              visible.map((entry, rank) => (
                <li
                  key={entry.value}
                  id={optionId(rank)}
                  role="option"
                  aria-selected={rank === active}
                  className="ui-select-i"
                  data-current={entry.value === current || undefined}
                  // `mousedown` et pas `click` : le blur du champ partirait
                  // avant le clic et refermerait la liste sous le curseur.
                  onMouseDown={(event) => {
                    event.preventDefault()
                    choose(entry)
                  }}
                  onMouseEnter={() => setActive(rank)}
                >
                  {entry.label}
                </li>
              ))
            )}
          </ul>,
          overlayHost(input.current),
        )}
    </div>
  )
}

// Pose la liste sous son champ, en `fixed`, à la largeur du champ ; vers le
// haut quand la place manque en dessous (même calcul que la version Stimulus).
function placeList(field: HTMLElement | null, list: HTMLElement | null) {
  if (!field || !list) return
  const box = field.getBoundingClientRect()
  const margin = 8
  const gap = 4
  const maxHeight = 256
  const below = window.innerHeight - box.bottom - gap - margin
  const above = box.top - gap - margin
  const wanted = Math.min(list.scrollHeight, maxHeight)
  const upward = below < wanted && above > below
  const width = Math.max(box.width, 200)

  list.style.width = `${width}px`
  list.style.maxHeight = `${Math.max(Math.min(maxHeight, upward ? above : below), 96)}px`
  list.style.left = `${Math.max(margin, Math.min(box.left, window.innerWidth - margin - width))}px`
  list.style.top = `${upward ? box.top - gap - list.offsetHeight : box.bottom + gap}px`
}
