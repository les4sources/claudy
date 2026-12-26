import type { FileRow } from './types'

// Une feuille à coin plié teintée par type, avec son extension ; pour une
// photo, sa vignette (sauf en petit).
export function FileIcon({ icon, size = 'm' }: { icon: FileRow['icon']; size?: 'm' | 'l' }) {
  if (icon.thumb) {
    return (
      <span className={`ui-doc-ic ui-doc-ic-${size} ui-doc-ic-thumb`}>
        <img src={icon.thumb} alt="" loading="lazy" decoding="async" draggable={false} />
      </span>
    )
  }
  return (
    <span className={`ui-doc-ic ui-doc-ic-${size} ui-doc-k-${icon.kind}`} aria-hidden="true">
      <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth={1.5} strokeLinejoin="round">
        <path d="M6 2h8l6 6v12a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2Z" />
        <path d="M14 2v6h6" />
      </svg>
      <b>{icon.badge}</b>
    </span>
  )
}

export function FolderIcon() {
  return (
    <span className="ui-doc-fic" aria-hidden="true">
      <svg width={30} height={30} viewBox="0 0 24 24" fill="currentColor">
        <path d="M3 6.5A2.5 2.5 0 0 1 5.5 4h3.6a2 2 0 0 1 1.6.8l1 1.4a2 2 0 0 0 1.6.8h5.2A2.5 2.5 0 0 1 21 9.5v8a2.5 2.5 0 0 1-2.5 2.5h-13A2.5 2.5 0 0 1 3 17.5z" />
      </svg>
    </span>
  )
}
