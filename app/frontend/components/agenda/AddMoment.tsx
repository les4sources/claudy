// Ajouter un moment ce jour-là : on choisit son type, ses horaires habituels
// suivent. On reste sur le trimestre affiché ; un type aux horaires variables
// ouvre le formulaire pour les préciser.
import { useRef, useState } from 'react'

import { sendVisit } from '../../utils/visits'
import { Dot, Icon, Popover } from '../ui'
import type { QuarterAdd, QuarterDay } from './quarter_types'

export function AddMoment({ day, add }: { day: QuarterDay; add: QuarterAdd }) {
  const button = useRef<HTMLButtonElement>(null)
  const [open, setOpen] = useState(false)
  const [busy, setBusy] = useState(false)
  const name = `Ajouter un rassemblement, ${day.title.toLowerCase()}`

  const pick = async (categoryId: number) => {
    setBusy(true)
    try {
      await sendVisit('post', add.url, { category_id: categoryId, date: day.date, from: add.from })
      setOpen(false)
    } catch {
      // Refusé ou coupé : le choix reste ouvert, `Flash` dit pourquoi.
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="ui-ag-add">
      <button ref={button} type="button" className="ui-ag-add-b" aria-haspopup="dialog" aria-expanded={open} aria-label={name} onClick={() => setOpen(!open)}>
        <Icon name="plus" size={16} />
      </button>
      {open && (
        <Popover anchor={button} width={290} label={name} onClose={() => setOpen(false)}>
          <div className="ui-ag-add-l">
            <p>{day.title}</p>
            {add.groups.map((group, rank) => (
              <div key={group.label}>
                <p className="ui-ag-add-k">{group.label}</p>
                {group.categories.map((category, index) => (
                  <button key={category.id} type="button" disabled={busy} autoFocus={rank === 0 && index === 0} onClick={() => void pick(category.id)}>
                    <Dot color={category.color} />
                    <span>{category.name}</span>
                    <small>{category.hour}</small>
                  </button>
                ))}
              </div>
            ))}
          </div>
        </Popover>
      )}
    </div>
  )
}
