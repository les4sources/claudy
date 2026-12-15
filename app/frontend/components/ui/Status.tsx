import { STATUS_SHAPES, type StatusKind } from './glyphs'

// Équivalent React de `ui_status` : une FORME et un mot, la couleur confirme.
export function Status({ kind, label }: { kind: StatusKind; label: string }) {
  return (
    <span className={`ui-st ui-st-${kind}`}>
      <svg viewBox="0 0 12 12" aria-hidden="true" dangerouslySetInnerHTML={{ __html: STATUS_SHAPES[kind] }} />
      {label}
    </span>
  )
}
