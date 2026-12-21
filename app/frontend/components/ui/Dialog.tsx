import { useEffect, useId, useRef, type ReactNode } from 'react'

import { Icon } from './Icon'

// Fenêtres des écrans React, sur un <dialog> natif (focus piégé, Échap et
// fond grisé fournis par le navigateur) :
// - `drawer` : le panneau qui glisse depuis la droite, pleine hauteur, comme
//   la fiche séjour (plein écran sur téléphone) ;
// - `modal` : la fenêtre centrée des petites questions (corriger une ligne,
//   confirmer une suppression).
//
// La fenêtre s'ouvre quand `open` passe à vrai et appelle `onClose` à la
// fermeture (Échap, croix, clic sur le fond). Le contenu reste rendu par
// React : pas de cadre Turbo « modal » ni de `render layout: "modal"`.
export function Dialog({
  open,
  onClose,
  title,
  over,
  kind = 'modal',
  footer,
  children,
}: {
  open: boolean
  onClose: () => void
  title: string
  over?: ReactNode
  kind?: 'modal' | 'drawer'
  footer?: ReactNode
  children: ReactNode
}) {
  const ref = useRef<HTMLDialogElement>(null)
  const titleId = useId()

  useEffect(() => {
    const dialog = ref.current
    if (!dialog) return
    if (open && !dialog.open) dialog.showModal()
    if (!open && dialog.open) dialog.close()
  }, [open])

  return (
    <dialog
      ref={ref}
      className={`ui-dlg ui-dlg-${kind}`}
      aria-labelledby={titleId}
      onClose={onClose}
      onCancel={(event) => {
        event.preventDefault()
        onClose()
      }}
      // Un clic sur le fond (le <dialog> lui-même, hors de son contenu) ferme.
      onMouseDown={(event) => {
        if (event.target === ref.current) onClose()
      }}
    >
      {open && (
        <div className="ui-dlg-in">
          <header className="ui-dlg-h">
            <div className="ui-dlg-t">
              {over && <p className="ui-over">{over}</p>}
              <h2 id={titleId} className="ui-dlg-title">
                {title}
              </h2>
            </div>
            <button type="button" className="ui-ibtn" aria-label="Fermer" onClick={onClose}>
              <Icon name="x" size={18} />
            </button>
          </header>
          <div className="ui-dlg-b">{children}</div>
          {footer && <footer className="ui-dlg-f">{footer}</footer>}
        </div>
      )}
    </dialog>
  )
}

// « Tu es sûr·e ? » : remplace le `turbo_confirm` (le confirm() natif) des
// vues Slim, dans le style de la nouvelle interface.
export function Confirm({
  open,
  title,
  children,
  confirmLabel,
  danger = false,
  busy = false,
  onConfirm,
  onCancel,
}: {
  open: boolean
  title: string
  children?: ReactNode
  confirmLabel: string
  danger?: boolean
  busy?: boolean
  onConfirm: () => void
  onCancel: () => void
}) {
  return (
    <Dialog
      open={open}
      onClose={onCancel}
      title={title}
      footer={
        <>
          <button
            type="button"
            className={`ui-btn ui-btn-s ${danger ? 'ui-btn-danger' : 'ui-btn-p'}`}
            disabled={busy}
            onClick={onConfirm}
          >
            {confirmLabel}
          </button>
          <button type="button" className="ui-btn ui-btn-s" onClick={onCancel}>
            Annuler
          </button>
        </>
      }
    >
      {children}
    </Dialog>
  )
}
