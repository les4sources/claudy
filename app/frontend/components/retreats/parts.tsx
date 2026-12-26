import type { ReactNode } from 'react'

import { formatCents } from '../../utils/money'
import { buildProgram, type ProgramDay } from './program'
import { capitalize, longDay } from './dates'
import type { Catalog, Estimate, StayChoices } from './types'

// Les petits blocs du formulaire des mises au vert, à la charte du funnel
// (sable et forêt, `stylesheets/retreat.css`). Pictos : ceux de FunnelIconsHelper.
const ICONS = {
  sparkles: 'M9.813 15.904 9 18.75l-.813-2.846a4.5 4.5 0 0 0-3.09-3.09L2.25 12l2.846-.813a4.5 4.5 0 0 0 3.09-3.09L9 5.25l.813 2.846a4.5 4.5 0 0 0 3.09 3.09L15.75 12l-2.846.813a4.5 4.5 0 0 0-3.09 3.09ZM18.259 8.715 18 9.75l-.259-1.035a3.375 3.375 0 0 0-2.455-2.456L14.25 6l1.036-.259a3.375 3.375 0 0 0 2.455-2.456L18 2.25l.259 1.035a3.375 3.375 0 0 0 2.456 2.456L21.75 6l-1.035.259a3.375 3.375 0 0 0-2.456 2.456Z',
  calendar: 'M6.75 3v2.25M17.25 3v2.25M3 18.75V7.5a2.25 2.25 0 0 1 2.25-2.25h13.5A2.25 2.25 0 0 1 21 7.5v11.25m-18 0A2.25 2.25 0 0 0 5.25 21h13.5A2.25 2.25 0 0 0 21 18.75m-18 0v-7.5A2.25 2.25 0 0 1 5.25 9h13.5A2.25 2.25 0 0 1 21 11.25v7.5',
  clock: 'M12 6v6h4.5m4.5 0a9 9 0 1 1-18 0 9 9 0 0 1 18 0Z',
  users: 'M15 19.128a9.38 9.38 0 0 0 2.625.372 9.337 9.337 0 0 0 4.121-.952 4.125 4.125 0 0 0-7.533-2.493M15 19.128v-.003c0-1.113-.285-2.16-.786-3.07M15 19.128v.106A12.318 12.318 0 0 1 8.624 21c-2.331 0-4.512-.645-6.374-1.766l-.001-.109a6.375 6.375 0 0 1 11.964-3.07M12 6.375a3.375 3.375 0 1 1-6.75 0 3.375 3.375 0 0 1 6.75 0Zm8.25 2.25a2.625 2.625 0 1 1-5.25 0 2.625 2.625 0 0 1 5.25 0Z',
  house: 'm2.25 12 8.954-8.955c.44-.439 1.152-.439 1.591 0L21.75 12M4.5 9.75v10.125c0 .621.504 1.125 1.125 1.125H9.75v-4.875c0-.621.504-1.125 1.125-1.125h2.25c.621 0 1.125.504 1.125 1.125V21h4.125c.621 0 1.125-.504 1.125-1.125V9.75',
  hall: 'M3 21h18M5.5 21V10.5m6.5 10.5V10.5m6.5 10.5V10.5M3 10.5h18L12 4 3 10.5Z',
  leaf: 'M11 20.5a7 7 0 0 1-1.2-13.9C15.5 5.4 17 4.9 19 2.5c1 2 2 4.2 2 8 0 5.5-4.8 10-10 10ZM2.5 21.5c0-3 1.9-5.4 5.1-6C10 15 12.5 13.5 13.5 12.5',
  utensils: 'M6.75 3v8.25a2.25 2.25 0 0 0 4.5 0V3M9 11.25V21M4.5 3v4.5M9 3v4.5M17.25 3c-1.243 0-2.25 1.848-2.25 4.125 0 1.98.762 3.632 1.777 4.037.28.111.473.38.473.681V21',
  info: 'M12 11.25v5.25M12 7.75v.01M21 12a9 9 0 1 1-18 0 9 9 0 0 1 18 0Z',
  check: 'm4.5 12.75 6 6 9-13.5',
  bag: 'M20.25 14.15v4.25c0 1.094-.787 2.036-1.872 2.18-2.087.277-4.216.42-6.378.42s-4.291-.143-6.378-.42c-1.085-.144-1.872-1.086-1.872-2.18v-4.25m16.5 0a2.18 2.18 0 0 0 .75-1.661V8.706c0-1.081-.768-2.015-1.837-2.175a48.114 48.114 0 0 0-3.413-.387m4.5 8.006c-.194.165-.42.295-.673.38A23.978 23.978 0 0 1 12 15.75c-2.648 0-5.195-.429-7.577-1.22a2.016 2.016 0 0 1-.673-.38m0 0A2.18 2.18 0 0 1 3 12.489V8.706c0-1.081.768-2.015 1.837-2.175a48.111 48.111 0 0 1 3.413-.387m7.5 0V5.25A2.25 2.25 0 0 0 13.5 3h-3a2.25 2.25 0 0 0-2.25 2.25v.894m7.5 0a48.667 48.667 0 0 0-7.5 0',
  cup: 'M4.5 9h12v6a4.5 4.5 0 0 1-4.5 4.5H9A4.5 4.5 0 0 1 4.5 15V9Zm12 1.5h1.25a2.5 2.5 0 0 1 0 5H16.5M8.25 3.5v2.25m4.5-2.25v2.25',
  screen: 'M3 4.5h18M4.5 4.5v10.5h15V4.5M12 15v3m0 0-3 3m3-3 3 3',
  previous: 'm15 18-6-6 6-6',
  next: 'm9 18 6-6-6-6',
} as const

export type IconName = keyof typeof ICONS

export function Glyph({ name, size = 20 }: { name: IconName; size?: number }) {
  return (
    <svg
      width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor"
      strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"
    >
      <path d={ICONS[name]} />
    </svg>
  )
}

export function SectionTitle({ icon, children }: { icon?: IconName; children: ReactNode }) {
  return (
    <h2 className="mav-sec">
      {icon && <span className="mav-sec-i"><Glyph name={icon} /></span>}
      <span className="mav-f">{children}</span>
    </h2>
  )
}

const STEPS = ['Votre mise au vert', 'Votre programme', 'Coordonnées']

export function Stepper({ current, labels = STEPS }: { current: number; labels?: string[] }) {
  return (
    <nav aria-label="Étapes" className="mav-steps">
      {labels.map((label, index) => {
        const rank = index + 1
        const state = rank < current ? 'is-done' : rank === current ? 'is-on' : ''
        return (
          <div key={label} className={`mav-step ${state}`} aria-current={rank === current ? 'step' : undefined}>
            <span className="mav-step-n">{rank < current ? '✓' : rank}</span>
            <span className="mav-step-t">{label}</span>
          </div>
        )
      })}
    </nav>
  )
}

// − 12 + : toujours borné, jamais de saisie hors limites.
export function Counter({
  label, value, min, max, onChange, hideLabel = false, format = String, unit = 'Une personne',
}: {
  label: string
  value: number
  min: number
  max: number
  onChange: (value: number) => void
  hideLabel?: boolean
  format?: (value: number) => string
  unit?: string
}) {
  return (
    <div role="group" aria-label={label}>
      {!hideLabel && <span className="mav-lab" aria-hidden="true">{label}</span>}
      <div className="mav-count">
        <button type="button" aria-label={`${unit} de moins`} disabled={value <= min} onClick={() => onChange(value - 1)}>−</button>
        <output aria-live="polite">{format(value)}</output>
        <button type="button" aria-label={`${unit} de plus`} disabled={value >= max} onClick={() => onChange(value + 1)}>+</button>
      </div>
    </div>
  )
}

export function Pill({ on, onClick, children, disabled }: { on: boolean; onClick: () => void; children: ReactNode; disabled?: boolean }) {
  return (
    <button type="button" className={`mav-pill${on ? ' is-on' : ''}`} aria-pressed={on} disabled={disabled} onClick={onClick}>
      {children}
    </button>
  )
}

// `tu` : le formulaire des stages tutoie, celui des mises au vert vouvoie.
export function Questions({ tu = false }: { tu?: boolean }) {
  return (
    <p className="mav-questions">
      Une question ? {tu ? 'Appelle' : 'Appelez'} Malau au <a href="tel:+32490467710"><b>+32 (0)490 46 77 10</b></a> ou {tu ? 'écris' : 'écrivez'} à{' '}
      <a href="mailto:sejours@les4sources.be">sejours@les4sources.be</a>
    </p>
  )
}

export function Programme({ choices, catalog }: { choices: StayChoices; catalog: Catalog }) {
  return <Timeline days={buildProgram(choices, catalog)} />
}

export function Timeline({ days }: { days: ProgramDay[] }) {
  return (
    <ol className="mav-prog">
      {days.map((day) => (
        <li key={day.rank}>
          <div className="mav-prog-d">
            <span>{day.lastRank ? `Jours ${day.rank + 1} à ${day.lastRank + 1}` : `Jour ${day.rank + 1}`}</span>
            {day.date && !day.lastRank && <span className="mav-f">{capitalize(longDay(day.date))}</span>}
          </div>
          <ul>
            {day.items.map((item) => (
              <li key={`${item.time}-${item.title}`} className={`mav-prog-i is-${item.kind}`}>
                <span className="mav-prog-h">{item.time}</span>
                <span className="mav-prog-dot" aria-hidden="true" />
                <span className="mav-prog-t">
                  <b>{item.title}</b>
                  {item.detail && <span>{item.detail}</span>}
                </span>
              </li>
            ))}
          </ul>
        </li>
      ))}
    </ol>
  )
}

export function Budget({ estimate }: { estimate: Estimate }) {
  return (
    <>
      <ul className="mav-lines">
        {estimate.lines.map((line) => (
          <li key={line.label}>
            <span>{line.label}</span>
            <span>{formatCents(line.amountCents)}</span>
          </li>
        ))}
      </ul>
      <div className="mav-total">
        <span>
          Total TVAC<small>TVA 0 %</small>
        </span>
        <span className="mav-f">{formatCents(estimate.totalCents)}</span>
      </div>
      <div className="mav-each">
        <span>Par personne</span>
        <span className="mav-f">{formatCents(estimate.perPersonCents)}</span>
      </div>
    </>
  )
}
