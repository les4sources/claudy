// Le calendrier de récolte : une ligne par partie de la plante (fleur, fruit…),
// une case par mois. En lecture (`HarvestGrid`), en miniature dans une liste
// (`MiniHarvest`), ou à cocher (`HarvestEditor`).
import type { SelectOption } from '../ui'
import type { HarvestWindow } from './types'
import { currentMonth, MONTHS } from './months'

const initial = (month: string) => month[0].toUpperCase()

export function PartDot({ part }: { part: string }) {
  return <i className={`ui-mp-dot is-${part}`} aria-hidden="true" />
}

function Months() {
  const now = currentMonth()
  return (
    <div className="ui-mp-row is-head" aria-hidden="true">
      <span />
      {MONTHS.map((month, index) => (
        <span key={month} className={index + 1 === now ? 'is-now' : undefined} title={month}>
          {initial(month)}
        </span>
      ))}
    </div>
  )
}

export function HarvestGrid({ windows, parts }: { windows: HarvestWindow[]; parts: SelectOption[] }) {
  return (
    <div className="ui-mp-grid">
      <Months />
      {windows.map(({ part, months }) => {
        const label = parts.find((option) => option.value === part)?.label ?? part
        return (
          <div className="ui-mp-row" key={part}>
            <span className="ui-mp-part">
              <PartDot part={part} />
              {label}
              <span className="ui-sr"> : {months.map((month) => MONTHS[month - 1]).join(', ')}</span>
            </span>
            {MONTHS.map((month, index) => (
              <span key={month} className={`ui-mp-cell${months.includes(index + 1) ? ` is-${part}` : ''}`} title={`${label}, ${month}`} aria-hidden="true" />
            ))}
          </div>
        )
      })}
    </div>
  )
}

export function MiniHarvest({ windows, parts }: { windows: HarvestWindow[]; parts: SelectOption[] }) {
  const summary = windows
    .map(({ part, months }) => `${parts.find((option) => option.value === part)?.label} : ${months.map((month) => MONTHS[month - 1]).join(', ')}`)
    .join(' ; ')
  return (
    <span className="ui-mp-mini" role="img" aria-label={summary} title={summary}>
      {windows.map(({ part, months }) => (
        <span key={part}>
          {MONTHS.map((month, index) => (
            <i key={month} className={months.includes(index + 1) ? `is-${part}` : undefined} />
          ))}
        </span>
      ))}
    </span>
  )
}

// Chaque case est une vraie case à cocher. Une partie sans mois ne se récolte
// pas : rien à « ajouter » ni à « retirer ».
export function HarvestEditor({ windows, parts, onChange }: { windows: HarvestWindow[]; parts: SelectOption[]; onChange: (windows: HarvestWindow[]) => void }) {
  const monthsOf = (part: string) => windows.find((window) => window.part === part)?.months ?? []
  const toggle = (part: string, month: number) => {
    const months = monthsOf(part)
    const next = months.includes(month) ? months.filter((other) => other !== month) : [...months, month].sort((a, b) => a - b)
    onChange(
      parts
        .map(({ value }) => ({ part: String(value), months: value === part ? next : monthsOf(String(value)) }))
        .filter((window) => window.months.length > 0),
    )
  }
  return (
    <div className="ui-mp-grid is-edit">
      <Months />
      {parts.map(({ value, label }) => {
        const part = String(value)
        return (
          <fieldset className="ui-mp-row" key={part}>
            <legend className="ui-sr">{label}</legend>
            <span className="ui-mp-part" aria-hidden="true">
              <PartDot part={part} />
              {label}
            </span>
            {MONTHS.map((month, index) => {
              const on = monthsOf(part).includes(index + 1)
              return (
                <label key={month} className={`ui-mp-cell${on ? ` is-${part}` : ''}`} title={`${label}, ${month}`}>
                  <input type="checkbox" className="ui-sr" checked={on} aria-label={`${label}, ${month}`} onChange={() => toggle(part, index + 1)} />
                </label>
              )
            })}
          </fieldset>
        )
      })}
    </div>
  )
}
