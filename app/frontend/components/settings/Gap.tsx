import { Money } from '../ui'

// L'écart d'un carnet ou d'un comptage : avec son signe, « juste » à zéro.
export function Gap({ cents }: { cents: number }) {
  return cents === 0 ? <span className="ui-set-gap is-zero">juste</span> : <span className="ui-set-gap">{cents > 0 && '+'}<Money cents={cents} strong /></span>
}
