// Une action qui se répète se coche une fois à la fois (issue #338) : des
// pastilles tant qu'elles tiennent, un compteur au-delà.
import { router } from '@inertiajs/react'

import { keep } from '../../utils/visits'
import type { LiveAction } from './types'

const MAX_DOTS = 8

export function Occurrences({ action, readonly }: { action: LiveAction; readonly: boolean }) {
  const { label, occurrences: total, completedOccurrences: done } = action
  const summary = `${done} sur ${total} faits`
  const step = (direction: 'up' | 'down') => router.patch(`${action.url}/complete_occurrence`, { direction }, keep)
  const less = { type: 'button' as const, 'aria-label': `Une fois de moins pour « ${label} » (${summary})`, onClick: () => step('down') }
  const more = { type: 'button' as const, 'aria-label': `Une fois de plus pour « ${label} » (${summary})`, onClick: () => step('up') }

  if (total > MAX_DOTS) {
    return (
      <div className="cy-count" title={summary}>
        {!readonly && (
          <button {...less} disabled={done === 0}>
            −
          </button>
        )}
        <span className={done >= total ? 'is-full' : undefined}>
          {done}/{total}
        </span>
        {!readonly && (
          <button {...more} disabled={done >= total}>
            +
          </button>
        )}
      </div>
    )
  }
  return (
    <div className="cy-dots" title={summary}>
      {Array.from({ length: total }, (_, index) => {
        const filled = index < done
        const last = index === done - 1
        const next = index === done
        const className = `cy-dot${filled ? ' is-on' : ''}`
        // Un clic coche la suivante ou décoche la dernière : les autres se lisent.
        return !readonly && (last || next) ? <button key={index} className={className} {...(last ? less : more)} /> : <span key={index} className={className} />
      })}
      <span className="ui-sr">{summary}</span>
    </div>
  )
}
