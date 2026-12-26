import type { Method, RequestPayload, VisitOptions } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useState, type AnchorHTMLAttributes, type ComponentPropsWithRef, type MouseEvent, type ReactElement, type ReactNode } from 'react'

import { keep } from '../../utils/visits'
import { Confirm } from './Dialog'
import { Icon } from './Icon'
import type { IconName } from './glyphs'

export type ButtonVariant = 'primary' | 'secondary' | 'ghost' | 'danger'

// Les boutons de la nouvelle interface (`.ui-btn`) : UNE action principale
// teal par écran, les autres en contour ; « ghost » pour une action discrète,
// « danger » pour ce qui supprime. `small` dans les lignes et les cartes.
// Avec `href`, c'est un lien qui a l'air d'un bouton (aller ailleurs).
//
// `loading` pendant un envoi : le rond qui tourne prend la place du
// pictogramme (ou du texte), la largeur ne bouge pas, un second clic ne fait
// rien et le focus reste là. `disabled`, c'est autre chose : pas possible.
export function Button({
  variant = 'secondary',
  small = false,
  loading = false,
  icon,
  href,
  external = false,
  children,
  className = '',
  onClick,
  ...rest
}: {
  variant?: ButtonVariant
  small?: boolean
  loading?: boolean
  // Un nom du design system, ou un tracé à soi (`<Glyph … />`).
  icon?: IconName | ReactElement
  href?: string
  // Un lien qui s'ouvre dans un autre onglet (une page publique, un PDF).
  external?: boolean
  children: ReactNode
} & ComponentPropsWithRef<'button'>) {
  const classes = ['ui-btn', VARIANT[variant], small && 'ui-btn-s', loading && !icon && 'is-covered', className].filter(Boolean).join(' ')
  const content = (
    <>
      {loading ? <span className="ui-spin" aria-hidden="true" /> : typeof icon === 'string' ? <Icon name={icon} size={small ? 16 : 18} /> : icon}
      {loading && !icon ? <span className="ui-btn-l">{children}</span> : children}
    </>
  )
  if (href) {
    return (
      <a
        className={classes}
        href={href}
        {...(external && { target: '_blank', rel: 'noopener' })}
        onClick={onClick as unknown as AnchorHTMLAttributes<HTMLAnchorElement>['onClick']}
        {...(rest as AnchorHTMLAttributes<HTMLAnchorElement>)}
      >
        {content}
      </a>
    )
  }
  return (
    <button
      type="button"
      className={classes}
      aria-busy={loading || undefined}
      // Pas `disabled` : le navigateur retirerait le focus en plein envoi.
      aria-disabled={loading || undefined}
      onClick={(event: MouseEvent<HTMLButtonElement>) => {
        if (loading) event.preventDefault()
        else onClick?.(event)
      }}
      {...rest}
    >
      {content}
    </button>
  )
}

const VARIANT: Record<ButtonVariant, string> = {
  primary: 'ui-btn-p',
  secondary: '',
  ghost: 'ui-btn-g',
  danger: 'ui-btn-danger',
}

// Bouton rond à pictogramme seul (`.ui-ibtn`) : son nom est dit par `label`.
export function IconButton({
  icon,
  label,
  outlined = false,
  small = false,
  ...rest
}: { icon: IconName | ReactElement; label: string; outlined?: boolean; small?: boolean } & Omit<ComponentPropsWithRef<'button'>, 'children'>) {
  const classes = ['ui-ibtn', outlined && 'ui-ibtn-o', small && 'ui-ibtn-s'].filter(Boolean).join(' ')
  return (
    <button type="button" className={classes} aria-label={label} title={label} {...rest}>
      {typeof icon === 'string' ? <Icon name={icon} size={small ? 16 : 18} /> : icon}
    </button>
  )
}

// Un GESTE : un bouton qui envoie tout de suite (valider, cocher, archiver,
// supprimer) vers le contrôleur Rails de toujours, qui répond `redirect_to`
// vers la page. On reste où l'on est (défilement et état gardés). Avec
// `confirm`, la fenêtre « Tu es sûr·e ? » passe d'abord ; elle reste ouverte si
// la connexion coupe (`Flash` le dit), pour recommencer d'ici.
// `iconOnly` : le pictogramme seul, dans une ligne serrée ; `children` devient
// son nom.
// Remplace `button_to` (+ `turbo_confirm`) et les réponses Turbo Stream.
export function ActionButton({
  href,
  method = 'post',
  data = {},
  confirm,
  variant = 'secondary',
  small = false,
  icon,
  iconOnly = false,
  children,
  onDone,
  visit = {},
}: {
  href: string
  method?: Method
  data?: RequestPayload
  confirm?: { title: string; text?: ReactNode; confirmLabel: string; cancelLabel?: string; danger?: boolean }
  variant?: ButtonVariant
  small?: boolean
  children: ReactNode
  onDone?: () => void
  // Une visite particulière (`only` : ne redemander que ce qui bouge).
  visit?: Omit<VisitOptions, 'method' | 'data'>
} & ({ icon: IconName; iconOnly: true; children: string } | { icon?: IconName; iconOnly?: false })) {
  const [asking, setAsking] = useState(false)
  const [busy, setBusy] = useState(false)

  const send = () => {
    if (busy) return
    setBusy(true)
    router.visit(href, {
      method,
      data,
      ...keep,
      ...visit,
      onSuccess: (page) => {
        setAsking(false)
        onDone?.()
        return visit.onSuccess?.(page)
      },
      onError: () => setAsking(false),
      onFinish: () => setBusy(false),
    })
  }

  const start = () => (confirm ? setAsking(true) : send())

  return (
    <>
      {iconOnly && icon ? (
        <IconButton icon={icon} label={String(children)} small={small} aria-busy={busy || undefined} onClick={start} />
      ) : (
        <Button variant={variant} small={small} icon={icon} loading={busy && !asking} onClick={start}>
          {children}
        </Button>
      )}
      {confirm && (
        <Confirm
          open={asking}
          title={confirm.title}
          confirmLabel={confirm.confirmLabel}
          cancelLabel={confirm.cancelLabel}
          danger={confirm.danger}
          busy={busy}
          onConfirm={send}
          onCancel={() => setAsking(false)}
        >
          {confirm.text}
        </Confirm>
      )}
    </>
  )
}

// Copier un texte (un lien de paiement, un code de bon cadeau) d'un clic.
export function CopyButton({ text, label = 'Copier' }: { text: string; label?: string }) {
  const [done, setDone] = useState(false)
  const copy = async () => {
    await navigator.clipboard?.writeText(text)
    setDone(true)
    window.setTimeout(() => setDone(false), 1800)
  }
  return (
    <Button small icon={done ? 'check' : 'copy'} className="ui-copy" onClick={copy} aria-live="polite">
      {done ? 'Copié' : label}
    </Button>
  )
}
