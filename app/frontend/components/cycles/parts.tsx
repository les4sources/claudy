// Ce que tous les écrans des Cycles montrent pareil.
import { hours } from '../../utils/hours'
import { Badge, Icon, SplitBar, Status } from '../ui'
import type { ActionRow, Cycle, LoadState, ReportHours, Target } from './types'

export const plural = (count: number, one: string, many = `${one}s`) => `${count} ${count > 1 ? many : one}`

export const LOAD: Record<LoadState, { tone: 'green' | 'yellow' | 'red'; label: string }> = {
  ok: { tone: 'green', label: 'Charge confortable' },
  idle: { tone: 'green', label: 'De la place' },
  tight: { tone: 'yellow', label: 'Charge soutenue' },
  overload: { tone: 'red', label: 'Charge dépassée' },
}

// « 3 × 2h = 6h », ou « 6h » quand l'action ne se fait qu'une fois.
export function hoursText({ hours: total, unitHours, occurrences }: ActionRow) {
  if (total <= 0) return null
  return occurrences > 1 && unitHours ? `${occurrences} × ${hours(unitHours)} = ${hours(total)}` : hours(total)
}

export function CycleTags({ cycle }: { cycle: Cycle }) {
  return <Status {...cycle.status} />
}

export function Deferred({ count }: { count: number }) {
  return count > 0 ? <Badge tone="yellow">Reportée {count} fois</Badge> : null
}

export function CategoryBadge({ action }: { action: ActionRow }) {
  return <Badge tone={action.category.tone}>{action.category.label}</Badge>
}

// Cochée ou pas, sans pouvoir y toucher.
export function Mark({ checked, label }: { checked: boolean; label: string }) {
  return (
    <span className={`cy-mark${checked ? ' is-on' : ''}`} role="img" aria-label={label}>
      {checked && <Icon name="check" size={13} />}
    </span>
  )
}

export function HoursSplit({ report, legend = true }: { report: ReportHours; legend?: boolean }) {
  return (
    <SplitBar
      label="Heures prévues"
      legend={legend}
      segments={[
        { label: 'Fait', value: report.done, text: hours(report.done), tone: 'green' },
        { label: 'Passé au suivant', value: report.deferred, text: hours(report.deferred), tone: 'yellow' },
        { label: 'Abandonné', value: report.dropped, text: hours(report.dropped), tone: 'grey' },
        { label: 'Encore en jeu', value: report.pending, text: hours(report.pending), tone: 'striped' },
      ]}
    />
  )
}

export const achievedText = (targets: Target[]) => `${targets.filter((target) => target.achieved).length} sur ${targets.length}`

// Les targets racontées, sans pouvoir y toucher (bilan, clôture).
export function TargetsRead({ targets }: { targets: Target[] }) {
  if (targets.length === 0) return null
  return (
    <div className="cy-tread">
      <p className="cy-h">
        Targets <span className="ui-muted">{achievedText(targets)}</span>
      </p>
      <ul>
        {targets.map((target) => (
          <li key={target.id}>
            <Mark checked={target.achieved} label={target.achieved ? 'Atteinte' : 'Pas atteinte'} />
            {target.label}
          </li>
        ))}
      </ul>
    </div>
  )
}
