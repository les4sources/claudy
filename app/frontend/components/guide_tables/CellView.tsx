// Ce qu'une cellule montre, selon le type de sa colonne.
import { Avatar } from '../ui'
import { BOOK_ICON } from './columns'
import { moneyLabel, peopleOf, resolvePage } from './format'
import { Glyph } from './Glyph'
import type { CellValue, Column, TableContext } from './types'

export function CellView({ column, value, context }: { column: Column; value: CellValue; context: TableContext }) {
  if (value === undefined || value === '' || (Array.isArray(value) && value.length === 0)) return null

  if (column.type === 'person') {
    return (
      <span className="gt-people">
        {peopleOf(value, context.people).map((person, index) => (
          <span key={`${person.name}-${index}`} className="gt-pp">
            <Avatar person={person} small />
            {person.name}
          </span>
        ))}
      </span>
    )
  }

  const text = String(value)
  if (column.type === 'select') {
    const option = column.options.find((choice) => choice.label === text)
    return <span className={`gt-chip gt-t-${option?.tint ?? 'grey'}`}>{text}</span>
  }
  if (column.type === 'link') {
    const page = resolvePage(text, context.pages)
    if (page) {
      return (
        <span className={`gt-gl${page.empty ? ' is-empty' : ''}`}>
          <Glyph d={BOOK_ICON} size={13} strokeWidth={2.2} />
          <span className="gt-tx">{page.title}</span>
        </span>
      )
    }
    return <span className="gt-tx gt-url">{text.startsWith('guide:') ? 'Chapitre retiré du Guide' : text}</span>
  }
  if (column.type === 'money') return <span className="gt-tx gt-num">{moneyLabel(text)}</span>
  return <span className="gt-tx">{text.replace(/\n+/g, ' · ')}</span>
}
