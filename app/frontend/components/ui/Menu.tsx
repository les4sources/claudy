import { useEffect, useId, useRef, useState, type ReactNode } from 'react'

export type MenuItem = { label: string; onSelect: () => void; danger?: boolean } | { heading: string }

// Petit menu « ⋯ » : un bouton, une liste d'actions. Se ferme au clic dehors,
// à Échap et après un choix. Les entrées `heading` titrent un groupe.
export function Menu({ label, items, children }: { label: string; items: MenuItem[]; children?: ReactNode }) {
  const [open, setOpen] = useState(false)
  const root = useRef<HTMLDivElement>(null)
  const id = useId()

  useEffect(() => {
    if (!open) return
    const close = (event: MouseEvent) => {
      if (!root.current?.contains(event.target as Node)) setOpen(false)
    }
    const escape = (event: KeyboardEvent) => {
      if (event.key === 'Escape') setOpen(false)
    }
    document.addEventListener('mousedown', close)
    document.addEventListener('keydown', escape)
    return () => {
      document.removeEventListener('mousedown', close)
      document.removeEventListener('keydown', escape)
    }
  }, [open])

  return (
    <div className="gm-menu" ref={root}>
      <button
        type="button"
        className="gm-ib"
        aria-label={label}
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={id}
        onClick={() => setOpen(!open)}
      >
        {children ?? (
          <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
            <circle cx="5" cy="12" r="2" />
            <circle cx="12" cy="12" r="2" />
            <circle cx="19" cy="12" r="2" />
          </svg>
        )}
      </button>
      {open && (
        <div className="gm-menu-list" role="menu" id={id}>
          {items.map((item, index) =>
            'heading' in item ? (
              <div key={index} className="gm-menu-h">
                {item.heading}
              </div>
            ) : (
              <button
                key={index}
                type="button"
                role="menuitem"
                className={`gm-menu-i${item.danger ? ' is-danger' : ''}`}
                onClick={() => {
                  setOpen(false)
                  item.onSelect()
                }}
              >
                {item.label}
              </button>
            ),
          )}
        </div>
      )}
    </div>
  )
}
