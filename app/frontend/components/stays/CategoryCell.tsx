// La catégorie d'un séjour dans la liste : elle se lit, un clic la change.
import { useEffect, useRef, useState } from 'react'

import { keep, sendVisit } from '../../utils/visits'
import { SearchableSelect, type SelectOption } from '../ui'

export function CategoryCell({ name, value, url, options }: { name: string; value: string; url: string; options: SelectOption[] }) {
  const [editing, setEditing] = useState(false)
  const box = useRef<HTMLDivElement>(null)
  useEffect(() => {
    if (editing) box.current?.querySelector('input')?.focus()
  }, [editing])

  if (!editing) {
    const label = options.find((option) => option.value === value)?.label
    return (
      <button type="button" className={`ui-sy-cat${label ? '' : ' is-empty'}`} aria-label={`Catégorie de ${name} : ${label ?? 'aucune'}. Modifier`} onClick={() => setEditing(true)}>
        {label ?? 'Choisir'}
      </button>
    )
  }
  const choose = (category: string) => {
    setEditing(false)
    if (category !== value) sendVisit('patch', url, { from: 'index', stay: { category } }, { ...keep, only: ['stays'] }).catch(() => {})
  }
  return (
    <div
      ref={box}
      className="ui-sy-cat-edit"
      data-row-modal-ignore
      onBlur={() => window.setTimeout(() => box.current && !box.current.contains(document.activeElement) && setEditing(false), 150)}
    >
      <SearchableSelect label={`Catégorie de ${name}`} hideLabel clearable placeholder="Aucune" options={options} value={value} onChange={choose} />
    </div>
  )
}
