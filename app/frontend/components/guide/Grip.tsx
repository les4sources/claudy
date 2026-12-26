import type { Reorder } from './reorder'

export function Grip({ label, size = 14, ...handlers }: { label: string; size?: number } & ReturnType<Reorder['grip']>) {
  return (
    <button type="button" className="ui-gd-grip" title="Glisser pour déplacer (ou flèches du clavier)" aria-label={`Déplacer « ${label} »`} {...handlers}>
      <svg width={size} height={size} viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
        {[6, 12, 18].flatMap((y) => [9, 15].map((x) => <circle key={`${x}-${y}`} cx={x} cy={y} r="1.8" />))}
      </svg>
    </button>
  )
}
