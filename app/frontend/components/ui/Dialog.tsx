import { useCallback, useEffect, useId, useLayoutEffect, useRef, useState, type KeyboardEvent, type ReactNode, type RefObject } from 'react'

import { Button, IconButton } from './Button'
import { MarkChanged } from './unsaved'

// Fenêtres des écrans React, sur un <dialog> natif (focus piégé, reste de la
// page inerte et fond grisé fournis par le navigateur) :
// - `drawer` : le panneau qui glisse depuis la droite, pleine hauteur, comme
//   la fiche séjour (plein écran sur téléphone) ;
// - `modal` : la fenêtre centrée des petites questions (corriger une ligne,
//   confirmer une suppression) ; `wide` pour un aperçu de fichier.
// Pour une vue qui prend tout l'écran (mode réunion) : `FullScreen`.
//
// La fenêtre s'ouvre quand `open` passe à vrai et appelle `onClose` à la
// fermeture (Échap, croix, clic sur le fond). Le contenu reste rendu par
// React : pas de cadre Turbo « modal » ni de `render layout: "modal"`.
//
// Une saisie ne se perd pas d'un clic à côté : dès qu'on a tapé ou choisi
// (liste cherchable, personnes) dans la fenêtre, Échap, la croix et le clic sur le fond demandent d'abord. La
// fenêtre le voit toute seule ; `dirty` le dit à sa place (`form.isDirty`, ou
// `false` quand tout s'enregistre au fil de l'eau). Les boutons du pied, eux,
// ferment comme ils l'ont décidé.
export function Dialog({
  open,
  onClose,
  title,
  over,
  kind = 'modal',
  wide = false,
  tools,
  footer,
  dirty,
  children,
}: {
  open: boolean
  onClose: () => void
  title: string
  over?: ReactNode
  kind?: 'modal' | 'drawer'
  wide?: boolean
  // Boutons-icônes à gauche de la croix (ligne précédente, suivante).
  tools?: ReactNode
  footer?: ReactNode
  dirty?: boolean
  children: ReactNode
}) {
  const ref = useRef<HTMLDialogElement>(null)
  const titleId = useId()
  const [typed, setTyped] = useState(false)
  const markChanged = useCallback(() => setTyped(true), [])
  const [leaving, setLeaving] = useState(false)
  const unmounted = useRef(false)
  useLayoutEffect(() => {
    unmounted.current = false
    return () => {
      unmounted.current = true
    }
  }, [])
  useModal(ref, open)

  useEffect(() => {
    if (open) return
    setTyped(false)
    setLeaving(false)
  }, [open])

  const askClose = () => {
    if (dirty ?? typed) setLeaving(true)
    else onClose()
  }

  return (
    <dialog
      ref={ref}
      className={`ui-dlg ui-dlg-${kind}${wide ? ' is-wide' : ''}`}
      aria-labelledby={titleId}
      // Fermée par le navigateur (et pas par nous, voir `useModal`).
      onClose={(event) => {
        if (event.target === ref.current && open && !ref.current.open && !unmounted.current) onClose()
      }}
      // `cancel` remonte aussi d'un choix de fichier annulé : ce n'est pas lui
      // qui ferme la fenêtre.
      onCancel={(event) => {
        if (event.target !== ref.current) return
        event.preventDefault()
        askClose()
      }}
      // Chrome ferme d'office au second Échap de suite, sans rien demander :
      // on prend la touche avant lui.
      onKeyDown={(event) => onEscape(event, () => (leaving ? setLeaving(false) : askClose()))}
      // Un clic sur le fond (le <dialog> lui-même, hors de son contenu) ferme.
      onMouseDown={(event) => {
        if (event.target === ref.current) askClose()
      }}
    >
      {open && (
        <div
          className="ui-dlg-in"
          onInput={(event) => {
            // Chercher n'est pas saisir : dans une liste, seul le choix compte.
            const field = event.target as HTMLInputElement
            if (field.type !== 'search' && field.getAttribute('role') !== 'combobox') setTyped(true)
          }}
        >
          <header className="ui-dlg-h">
            <div className="ui-dlg-t">
              {over && <p className="ui-over">{over}</p>}
              <h2 id={titleId} className="ui-dlg-title">
                {title}
              </h2>
            </div>
            <div className="ui-dlg-tools">
              {tools}
              <IconButton icon="x" label="Fermer" onClick={askClose} />
            </div>
          </header>
          <div className="ui-dlg-b">
            <MarkChanged value={markChanged}>{children}</MarkChanged>
          </div>
          {leaving ? (
            <footer className="ui-dlg-f ui-dlg-leave" role="alert">
              <p>Tu as des changements non enregistrés.</p>
              <Button small variant="primary" autoFocus onClick={() => setLeaving(false)}>
                Continuer
              </Button>
              <Button small onClick={onClose}>
                Quitter sans enregistrer
              </Button>
            </footer>
          ) : (
            footer && <footer className="ui-dlg-f">{footer}</footer>
          )}
        </div>
      )}
    </dialog>
  )
}

// Une vue qui prend TOUT l'écran (le mode réunion) : sa propre barre, son
// propre bouton pour quitter ; Échap appelle `onEscape` s'il est donné.
export function FullScreen({
  label,
  className = '',
  onEscape: leave,
  children,
}: {
  label: string
  className?: string
  onEscape?: () => void
  children: ReactNode
}) {
  const ref = useRef<HTMLDialogElement>(null)
  useModal(ref, true)
  return (
    <dialog
      ref={ref}
      className={`ui-full ${className}`.trim()}
      aria-label={label}
      onCancel={(event) => event.target === ref.current && event.preventDefault()}
      onKeyDown={(event) => onEscape(event, () => leave?.())}
    >
      {children}
    </dialog>
  )
}

// Une fenêtre nue, ouverte tant qu'elle est rendue : la palette ⌘K, la feuille
// « Plus » du téléphone, le panneau d'un séjour. Elle ne fournit que la
// fermeture (Échap, clic sur le fond) ; le reste est à son contenu.
export function Overlay({
  label,
  className,
  onClose,
  children,
}: {
  label: string
  className: string
  onClose: () => void
  children: ReactNode
}) {
  const ref = useRef<HTMLDialogElement>(null)
  useModal(ref, true)
  return (
    <dialog
      ref={ref}
      className={className}
      aria-label={label}
      onCancel={(event) => {
        if (event.target !== ref.current) return
        event.preventDefault()
        onClose()
      }}
      onKeyDown={(event) => onEscape(event, onClose)}
      onMouseDown={(event) => {
        if (event.target === ref.current) onClose()
      }}
    >
      {children}
    </dialog>
  )
}

// `showModal` à l'ouverture, `close` à la fermeture ET quand le composant s'en
// va encore ouvert : c'est `close` qui rend le focus au bouton d'où l'on vient.
// Un champ marqué `data-autofocus` reçoit le focus à la place de la croix.
function useModal(ref: RefObject<HTMLDialogElement | null>, open: boolean) {
  useLayoutEffect(() => {
    const dialog = ref.current
    if (!dialog || !open) return
    dialog.showModal()
    dialog.querySelector<HTMLElement>('[data-autofocus]')?.focus()
    return () => dialog.close()
  }, [ref, open])
}

function onEscape(event: KeyboardEvent, act: () => void) {
  // Déjà servi : une liste ou un menu ouvert dans la fenêtre s'est fermé.
  if (event.key !== 'Escape' || event.defaultPrevented) return
  event.preventDefault()
  event.stopPropagation()
  act()
}

// « Tu es sûr·e ? » : remplace le `turbo_confirm` (le confirm() natif) des
// vues Slim, dans le style de la nouvelle interface.
//
// Confirmer « Annuler le séjour » à côté d'un bouton « Annuler » ne se lit pas :
// dans ce cas, dire ce qu'on garde (`cancelLabel="Garder le séjour"`). Sans
// `cancelLabel`, le second bouton devient « Ne rien changer ».
export function Confirm({
  open,
  title,
  children,
  confirmLabel,
  cancelLabel = /^annuler/i.test(confirmLabel) ? 'Ne rien changer' : 'Annuler',
  danger = false,
  busy = false,
  onConfirm,
  onCancel,
}: {
  open: boolean
  title: string
  children?: ReactNode
  confirmLabel: string
  cancelLabel?: string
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
      dirty={false}
      footer={
        <>
          <Button small variant={danger ? 'danger' : 'primary'} loading={busy} onClick={onConfirm}>
            {confirmLabel}
          </Button>
          <Button small onClick={onCancel}>
            {cancelLabel}
          </Button>
        </>
      }
    >
      {children}
    </Dialog>
  )
}
