import type { Method, RequestPayload } from '@inertiajs/core'
import { router } from '@inertiajs/react'
import { useState, type ButtonHTMLAttributes, type ReactNode } from 'react'

import { keep } from '../../utils/visits'
import { Confirm } from './Dialog'
import { Icon } from './Icon'
import type { IconName } from './glyphs'

export type ButtonVariant = 'primary' | 'secondary' | 'ghost' | 'danger'

// Les boutons de la nouvelle interface (`.ui-btn`) : UNE action principale
// teal par écran, les autres en contour ; « ghost » pour une action discrète,
// « danger » pour ce qui supprime. `small` dans les lignes et les cartes.
// Avec `href`, c'est un lien qui a l'air d'un bouton (aller ailleurs).
export function Button({
  variant = 'secondary',
  small = false,
  icon,
  href,
  children,
  className = '',
  ...rest
}: {
  variant?: ButtonVariant
  small?: boolean
  icon?: IconName
  href?: string
  children: ReactNode
} & ButtonHTMLAttributes<HTMLButtonElement>) {
  const classes = ['ui-btn', VARIANT[variant], small && 'ui-btn-s', className].filter(Boolean).join(' ')
  const content = (
    <>
      {icon && <Icon name={icon} size={small ? 16 : 18} />}
      {children}
    </>
  )
  if (href) {
    return (
      <a className={classes} href={href}>
        {content}
      </a>
    )
  }
  return (
    <button type="button" className={classes} {...rest}>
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
  ...rest
}: { icon: IconName; label: string; outlined?: boolean } & ButtonHTMLAttributes<HTMLButtonElement>) {
  return (
    <button type="button" className={`ui-ibtn${outlined ? ' ui-ibtn-o' : ''}`} aria-label={label} title={label} {...rest}>
      <Icon name={icon} size={18} />
    </button>
  )
}

// Un GESTE : un bouton qui envoie tout de suite (valider, cocher, archiver,
// supprimer) vers le contrôleur Rails de toujours, qui répond `redirect_to`
// vers la page. On reste où l'on est (défilement et état gardés). Avec
// `confirm`, la fenêtre « Tu es sûr·e ? » passe d'abord.
// Remplace `button_to` (+ `turbo_confirm`) et les réponses Turbo Stream.
export function ActionButton({
  href,
  method = 'post',
  data = {},
  confirm,
  variant = 'secondary',
  small = false,
  icon,
  children,
  onDone,
}: {
  href: string
  method?: Method
  data?: RequestPayload
  confirm?: { title: string; text?: ReactNode; confirmLabel: string; danger?: boolean }
  variant?: ButtonVariant
  small?: boolean
  icon?: IconName
  children: ReactNode
  onDone?: () => void
}) {
  const [asking, setAsking] = useState(false)
  const [busy, setBusy] = useState(false)

  const send = () => {
    setBusy(true)
    router.visit(href, {
      method,
      data,
      ...keep,
      onSuccess: () => onDone?.(),
      onFinish: () => {
        setBusy(false)
        setAsking(false)
      },
    })
  }

  return (
    <>
      <Button variant={variant} small={small} icon={icon} disabled={busy} onClick={() => (confirm ? setAsking(true) : send())}>
        {children}
      </Button>
      {confirm && (
        <Confirm
          open={asking}
          title={confirm.title}
          confirmLabel={confirm.confirmLabel}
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
    <button type="button" className="ui-btn ui-btn-s ui-copy" onClick={copy} aria-live="polite">
      <Icon name={done ? 'check' : 'copy'} size={16} />
      {done ? 'Copié' : label}
    </button>
  )
}
