import { Badge, Money, type BadgeTone } from '../ui'
import type { Margin } from './types'

// Un prix qui peut manquer : un don n'a pas de prix d'achat.
export function Price({ cents, strong = false }: { cents: number | null; strong?: boolean }) {
  return cents === null ? <span className="ui-muted">—</span> : <Money cents={cents} strong={strong} />
}

// La marge sur le prix d'achat : rouge sous l'objectif minimum, orange juste
// au-dessus, verte ensuite (Michael, 2026-09-30).
export function MarginRate({ margin }: { margin: Margin }) {
  if (!margin) return <span className="ui-muted">—</span>
  return (
    <span className={`ui-cat-margin is-${margin.level}`} title={margin.hint}>
      {margin.percent} %
    </span>
  )
}

const TONES: Record<string, BadgeTone> = { bar: 'yellow', grocery: 'green', dph: 'blue', craft: 'activity', bread: 'table', meal: 'table' }

export function ChannelBadge({ channel, label }: { channel: string; label: string }) {
  return <Badge tone={TONES[channel] ?? 'neutral'}>{label}</Badge>
}
