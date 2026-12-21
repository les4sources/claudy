import { useEffect, type ReactNode } from 'react'

// Fenêtre modale des tableaux (ajouter, importer) : fond voilé, Échap ferme.
export function Dialog({ title, onClose, wide = false, children }: { title: string; onClose: () => void; wide?: boolean; children: ReactNode }) {
  useEffect(() => {
    const escape = (event: KeyboardEvent) => {
      if (event.key === 'Escape' && !document.querySelector('.ui-pop')) onClose()
    }
    document.addEventListener('keydown', escape)
    return () => document.removeEventListener('keydown', escape)
  }, [onClose])
  return (
    <div className="gt-modal-wrap">
      <button type="button" className="gt-scrim" aria-label="Fermer" onClick={onClose} />
      <div className={`gt-modal${wide ? ' is-wide' : ''}`} role="dialog" aria-modal="true" aria-label={title}>
        <div className="gt-modal-h">
          <h2 className="gt-modal-t">{title}</h2>
          <button type="button" className="gm-ib" aria-label="Fermer" onClick={onClose}>
            <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true">
              <path d="M6 6l12 12M18 6L6 18" />
            </svg>
          </button>
        </div>
        {children}
      </div>
    </div>
  )
}
