// Les petites pièces dont toutes les sections de la fiche se servent.
import { useId, useState, type FormEvent, type ReactNode } from 'react'

import { Button, Confirm, Icon, Status, type ButtonVariant, type IconName } from '../ui'
import { gestureKey, useGestures, type Method } from './sheet'
import type { StatusOf } from './types'

export function Section({ title, meta, children }: { title: string; meta?: ReactNode; children: ReactNode }) {
  const id = useId()
  return (
    <section className="ui-sd-sec" aria-labelledby={id}>
      <div className="ui-sd-sec-h">
        <h3 className="ui-h3" id={id}>
          {title}
        </h3>
        {meta}
      </div>
      {children}
    </section>
  )
}

export const Total = ({ children }: { children: string }) => <span className="ui-sd-item-a">{children}</span>

// Un élément du séjour : ce que c'est, ce qu'il couvre, où il en est (dessous),
// ce qu'il coûte (à droite). `children` : ses gestes, au pied de la carte.
export function Item({
  icon,
  lead,
  title,
  detail,
  statuses = [],
  amount,
  children,
}: {
  icon?: IconName
  lead?: ReactNode
  title: string
  detail?: ReactNode
  statuses?: StatusOf[]
  amount?: string | null
  children?: ReactNode
}) {
  return (
    <li className="ui-sd-item">
      {icon && (
        <span className="ui-sd-item-i">
          <Icon name={icon} size={20} />
        </span>
      )}
      {lead}
      <div className="ui-sd-item-m">
        <b>{title}</b>
        {detail && <span>{detail}</span>}
        {statuses.length > 0 && (
          <div className="ui-sd-item-st">
            {statuses.map((status) => (
              <Status key={status.label} {...status} />
            ))}
          </div>
        )}
        {children}
      </div>
      {amount && <span className="ui-sd-item-a">{amount}</span>}
    </li>
  )
}

export const Items = ({ children }: { children: ReactNode }) => <ul className="ui-sd-items">{children}</ul>

export type Ask = { title: string; text?: ReactNode; confirmLabel: string; cancelLabel?: string; danger?: boolean }

// Un geste de la fiche en un bouton : le pendant d'`ActionButton` hors Inertia.
export function Act({
  url,
  method = 'patch',
  data,
  confirm,
  variant,
  small = true,
  icon,
  title,
  children,
}: {
  url: string
  method?: Method
  data?: object
  confirm?: Ask
  variant?: ButtonVariant
  small?: boolean
  icon?: IconName
  title?: string
  children: ReactNode
}) {
  const { act, busy } = useGestures()
  const [asking, setAsking] = useState(false)
  const mine = busy === gestureKey(url, method, data)
  const send = async () => {
    await act(url, method, data)
    setAsking(false)
  }
  return (
    <>
      <Button variant={variant} small={small} icon={icon} title={title} loading={mine && !asking} onClick={() => (confirm ? setAsking(true) : send())}>
        {children}
      </Button>
      {confirm && <AskFirst ask={confirm} open={asking} busy={mine} onConfirm={send} onCancel={() => setAsking(false)} />}
    </>
  )
}

export function AskFirst({ ask, ...rest }: { ask: Ask; open: boolean; busy: boolean; onConfirm: () => void; onCancel: () => void }) {
  return (
    <Confirm title={ask.title} confirmLabel={ask.confirmLabel} cancelLabel={ask.cancelLabel} danger={ask.danger} {...rest}>
      {ask.text}
    </Confirm>
  )
}

// Un petit formulaire de la fiche. Refusé, il garde ce qu'on a tapé.
export function ActForm({
  url,
  method = 'post',
  data,
  submit,
  onDone,
  extra,
  className = 'ui-sd-form',
  children,
}: {
  url: string
  method?: Method
  data: () => object
  submit: string
  onDone?: () => void
  extra?: ReactNode
  className?: string
  children: ReactNode
}) {
  const { act } = useGestures()
  const [sending, setSending] = useState(false)
  const send = async (event: FormEvent) => {
    event.preventDefault()
    if (sending) return
    setSending(true)
    const accepted = await act(url, method, data())
    setSending(false)
    if (accepted) onDone?.()
  }
  return (
    <form className={className} onSubmit={send}>
      {children}
      <div className="ui-form-act ui-pay-wide">
        <Button type="submit" small variant="primary" loading={sending}>
          {submit}
        </Button>
        {extra}
      </div>
    </form>
  )
}

// Ce qu'on ajoute reste replié derrière son bouton : on vient d'abord lire.
export function Reveal({ label, icon = 'plus', open: initial = false, children }: { label: string; icon?: IconName; open?: boolean; children: (close: () => void) => ReactNode }) {
  const [open, setOpen] = useState(initial)
  return (
    <div className="ui-sd-add">
      <Button small icon={open ? 'x' : icon} aria-expanded={open} onClick={() => setOpen(!open)}>
        {open ? 'Replier' : label}
      </Button>
      {open && children(() => setOpen(false))}
    </div>
  )
}
