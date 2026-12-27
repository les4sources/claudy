import { useId, type ReactNode } from 'react'

import type { Reading } from '../../../utils/map_relief_engine'

export type Option<T> = { value: T; label: string; detail?: string; title?: string }

// Un réglage parmi quelques-uns, appliqué tout de suite au relief : des pastilles
// serrées, le choix en cours enfoncé.
export function Choice<T extends string | number>({
  label,
  options,
  value,
  onChoose,
  columns,
}: {
  label: string
  options: Option<T>[]
  value: T | null
  onChoose: (value: T) => void
  columns?: number
}) {
  const id = useId()
  return (
    <div className="ui-rl-field">
      <p className="ui-rl-l" id={id}>
        {label}
      </p>
      <div className="ui-rl-choice" role="group" aria-labelledby={id} style={{ gridTemplateColumns: `repeat(${columns ?? options.length}, minmax(0, 1fr))` }}>
        {options.map((option) => (
          <button key={option.value} type="button" title={option.title} aria-pressed={option.value === value} onClick={() => onChoose(option.value)}>
            {option.label}
            {option.detail && <small>{option.detail}</small>}
          </button>
        ))}
      </div>
    </div>
  )
}

export function Slider({
  label,
  reading,
  onChange,
  ...input
}: {
  label: string
  reading: string
  min: number
  max: number
  step: number
  value: number
  onChange: (value: number) => void
}) {
  const id = useId()
  return (
    <div className="ui-rl-field">
      <p className="ui-rl-l">
        <label htmlFor={id}>{label}</label>
        <output htmlFor={id}>{reading}</output>
      </p>
      <input id={id} type="range" className="ui-rl-range" {...input} aria-valuetext={reading} onChange={(event) => onChange(Number(event.target.value))} />
    </div>
  )
}

export function Toggle({ label, hint, checked, onChange }: { label: string; hint: string; checked: boolean; onChange: (on: boolean) => void }) {
  return (
    <label className="ui-rl-toggle">
      <input type="checkbox" className="ui-map-check" checked={checked} onChange={(event) => onChange(event.target.checked)} />
      <span>
        {label}
        <small>{hint}</small>
      </span>
    </label>
  )
}

export function Part({ title, children }: { title?: string; children: ReactNode }) {
  return (
    <section className="ui-map-part ui-rl-part">
      {title && <h3 className="ui-map-part-t">{title}</h3>}
      {children}
    </section>
  )
}

export function Readings({ rows }: { rows: Reading[] }) {
  return (
    <dl className="ui-rl-read">
      {rows.map(({ label, value }) => (
        <div key={label}>
          <dt>{label}</dt>
          <dd>{value}</dd>
        </div>
      ))}
    </dl>
  )
}
