// Les gestes d'une demande : les boutons du métier qui regarde (choisis par
// Rails, `gestures`), et « ⋯ » pour ce qui ne se fait pas tous les jours. La
// personne qui s'en charge est TOUJOURS nommée : les postes sont partagés sous
// un compte commun.
import { useState } from 'react'

import { sendVisit } from '../../utils/visits'
import { ActionButton, Button, Confirm, Dialog, Menu, PeoplePicker, TextField, type MenuItem } from '../ui'
import { StaySearch } from './StaySearch'
import type { Gesture, Order, Person, StayChoice } from './types'

type Window = 'assign' | 'cancel' | 'attach' | 'delete'

export function OrderActions({ order, people, staySearchUrl }: { order: Order; people: Person[]; staySearchUrl: string }) {
  const [open, setOpen] = useState<Window | null>(null)
  const close = () => setOpen(null)
  return (
    <div className="ui-kt-act">
      {order.gestures.map((gesture) => (
        <GestureButton key={gesture} gesture={gesture} order={order} onOpen={setOpen} />
      ))}
      <Menu label={`Plus d’actions : ${order.client}`} items={menuItems(order, setOpen)} />
      {open === 'assign' && <AssignDialog order={order} people={people} onClose={close} />}
      {open === 'cancel' && <CancelDialog order={order} onClose={close} />}
      {open === 'attach' && <AttachDialog order={order} url={staySearchUrl} onClose={close} />}
      {open === 'delete' && <DeleteDialog order={order} onClose={close} />}
    </div>
  )
}

function GestureButton({ gesture, order, onOpen }: { gesture: Gesture; order: Order; onOpen: (window: Window) => void }) {
  const { urls } = order
  switch (gesture) {
    case 'take':
      return (
        <Button small variant="primary" onClick={() => onOpen('assign')}>
          Je m’en charge
        </Button>
      )
    case 'assign':
      return (
        <Button small variant="primary" onClick={() => onOpen('assign')}>
          Confier à…
        </Button>
      )
    case 'accept':
    case 'accept_mine':
      return (
        <ActionButton small variant="primary" icon="check" method="patch" href={urls.accept}>
          {gesture === 'accept_mine' ? 'Oui, je cuisine' : 'Oui'}
        </ActionButton>
      )
    case 'refuse':
      return (
        <Button small className="ui-kt-no" href={urls.refusal}>
          Pas possible
        </Button>
      )
    case 'firm':
      return (
        <ActionButton small variant="primary" method="patch" href={urls.status} data={{ status: 'requested' }}>
          Demande ferme
        </ActionButton>
      )
    case 'confirm':
      return (
        <ActionButton small method="patch" href={urls.status} data={{ status: 'confirmed' }}>
          Confirmer
        </ActionButton>
      )
    case 'cancel':
      return (
        <Button small onClick={() => onOpen('cancel')}>
          Annuler
        </Button>
      )
  }
}

function menuItems(order: Order, open: (window: Window) => void): MenuItem[] {
  const { menu, urls } = order
  const items: MenuItem[] = [{ label: 'Modifier la demande', icon: 'pencil', href: urls.edit }]
  if (order.stay) items.push({ label: 'Ouvrir le séjour', icon: 'bed', href: order.stay.url })
  // Née avant son séjour : on la rattache ici, une fois pour toutes.
  if (menu.attach) items.push({ label: 'Rattacher à un séjour…', icon: 'bed', onSelect: () => open('attach') })
  if (menu.assign) items.push({ label: menu.assign, icon: 'users', onSelect: () => open('assign') })
  if (menu.shopping) items.push({ label: 'Liste de courses', icon: 'receipt', onSelect: () => window.open(urls.shopping, '_blank', 'noopener') })
  if (menu.statuses.length > 0 || menu.cancel) items.push({ heading: 'Côté client' })
  menu.statuses.forEach((status) =>
    // Un refus se lit dans le message en tête de page (`Flash`).
    items.push({ label: status.label, onSelect: () => void sendVisit('patch', urls.status, { status: status.value }).catch(() => {}) }),
  )
  if (menu.cancel) items.push({ label: 'Annuler la demande…', onSelect: () => open('cancel') })
  items.push({ heading: 'Retirer' })
  if (menu.withdraw) items.push({ label: 'Se désister…', danger: true, href: urls.refusal })
  items.push({ label: 'Supprimer la demande…', icon: 'trash', danger: true, onSelect: () => open('delete') })
  return items
}

// Un geste avec sa fenêtre : elle se ferme quand Rails a dit oui, reste ouverte
// sinon (le motif de Rails est dans le message en tête de page).
function useGesture(onClose: () => void) {
  const [busy, setBusy] = useState(false)
  const send = async (method: 'patch' | 'delete', url: string, data: Record<string, string | number> = {}) => {
    if (busy) return
    setBusy(true)
    try {
      await sendVisit(method, url, data)
      onClose()
    } catch {
      setBusy(false)
    }
  }
  return { busy, send }
}

const about = (order: Order) => [order.client, order.label, order.date.main].join(' · ')

function AssignDialog({ order, people, onClose }: { order: Order; people: Person[]; onClose: () => void }) {
  const [chosen, setChosen] = useState<number[]>([])
  const { busy, send } = useGesture(onClose)
  return (
    <Dialog
      open
      onClose={onClose}
      over={about(order)}
      title="Qui s’en charge ?"
      footer={
        <>
          <Button small variant="primary" loading={busy} disabled={chosen.length === 0} onClick={() => send('patch', order.urls.assign, { human_id: chosen[0] })}>
            Confier
          </Button>
          <Button small onClick={onClose}>
            Annuler
          </Button>
        </>
      }
    >
      <PeoplePicker label="Personne" people={people} selected={chosen} onChange={setChosen} />
    </Dialog>
  )
}

function CancelDialog({ order, onClose }: { order: Order; onClose: () => void }) {
  const [reason, setReason] = useState('')
  const { busy, send } = useGesture(onClose)
  const ready = reason.trim() !== ''
  const submit = () => ready && send('patch', order.urls.status, { status: 'cancelled', cancellation_reason: reason })
  return (
    <Dialog
      open
      onClose={onClose}
      over={about(order)}
      title="Annuler la demande"
      footer={
        <>
          <Button small variant="danger" loading={busy} disabled={!ready} onClick={submit}>
            Annuler la demande
          </Button>
          <Button small onClick={onClose}>
            Ne rien changer
          </Button>
        </>
      }
    >
      <TextField
        label="Motif de l’annulation"
        hint="La cuisine le reçoit, pas le client."
        data-autofocus
        value={reason}
        onChange={(event) => setReason(event.target.value)}
        onKeyDown={(event) => event.key === 'Enter' && submit()}
      />
    </Dialog>
  )
}

function AttachDialog({ order, url, onClose }: { order: Order; url: string; onClose: () => void }) {
  const [stay, setStay] = useState<StayChoice | null>(null)
  const { busy, send } = useGesture(onClose)
  return (
    <Dialog
      open
      onClose={onClose}
      over={about(order)}
      title="Rattacher à un séjour"
      footer={
        <>
          <Button small variant="primary" loading={busy} disabled={!stay} onClick={() => stay && send('patch', order.urls.attach, { stay_id: stay.id })}>
            Rattacher
          </Button>
          <Button small onClick={onClose}>
            Annuler
          </Button>
        </>
      }
    >
      <StaySearch url={url} stay={stay} onChange={setStay} />
      <p className="ui-hint">Une fois rattachée, elle ne change plus de séjour.</p>
    </Dialog>
  )
}

function DeleteDialog({ order, onClose }: { order: Order; onClose: () => void }) {
  const { busy, send } = useGesture(onClose)
  return (
    <Confirm open title="Supprimer la demande ?" confirmLabel="Supprimer" danger busy={busy} onConfirm={() => send('delete', order.urls.destroy)} onCancel={onClose}>
      {order.menu.deleteText}
    </Confirm>
  )
}
