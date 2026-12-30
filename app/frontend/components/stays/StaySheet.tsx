// LA FICHE D'UN SÉJOUR (maquette validée, Michael 2026-10-24), en page
// (`pages/stays/show.tsx`) comme en panneau (`mount.tsx`). De haut en bas : qui
// et quand, où en est le dossier, les faits qu'on vient vérifier, la note
// interne, puis l'argent, la composition, les activités, la cuisine, la note
// pour le client et la facturation. Au pied, UNE action principale selon le statut ; les autres dans
// le menu « ⋯ ».
import { useEffect, useState } from 'react'

import { Badge, Button, CopyButton, Dialog, Icon, IconButton, Menu, Notice, PLATFORMS, PlatformIcon, SearchableSelect, Status, TextField, type MenuItem } from '../ui'
import { ActivitiesSection } from './ActivitiesSection'
import { BillingSection } from './BillingSection'
import { BarSection, CautionsSection, PartySection, ServicesSection } from './ExtrasSections'
import { MoneySection } from './MoneySection'
import { NoteBlock } from './NoteBlock'
import { Act, ActForm, AskFirst, Item, Items, Section, type Ask } from './parts'
import { GesturesProvider, gestureKey, useGestures, useSheet, type Message } from './sheet'
import type { Kitchen, PendingChange, Sheet } from './types'

export function StaySheet({ initial, onClose }: { initial: Sheet; onClose?: () => void }) {
  const { sheet, setSheet, message, setMessage, gestures } = useSheet(initial)
  // La page est revenue de Rails (un commentaire posté) : ses données font foi.
  useEffect(() => setSheet(initial), [initial, setSheet])

  // Du panneau, modifier puis enregistrer ramène ICI, fiche rouverte
  // (`StaysController#stay_return_path`, `stay_details_controller.js`).
  const editUrl = onClose ? withReturn(sheet.actions.editUrl, sheet.id) : sheet.actions.editUrl

  return (
    <GesturesProvider value={gestures}>
      <div className="ui-sd" id={`stay-details-${sheet.id}`}>
        <Head sheet={sheet} onClose={onClose} />
        <div className="ui-sd-body">
          <Facts sheet={sheet} />
          {/* Ce que l’équipe doit savoir se lit en premier (Michael 2026-12-30). */}
          <Section title="Note interne" meta={sheet.notes.internal.edited && <span className="ui-sd-meta">{sheet.notes.internal.edited}</span>}>
            <NoteBlock
              note={sheet.notes.internal}
              field="internal_notes"
              label="Note interne"
              placeholder="Ce que l’équipe doit savoir sur ce séjour…"
              empty="Aucune note. Cliquer pour en ajouter une."
              look="postit"
              editor={sheet.editor}
            />
          </Section>
          {sheet.pendingChange && <Change change={sheet.pendingChange} />}
          <MoneySection money={sheet.money} />
          <Composition lines={sheet.composition} editUrl={editUrl} />
          <ActivitiesSection activities={sheet.activities} />
          <Timeline steps={sheet.timeline} />
          <KitchenSection kitchen={sheet.kitchen} />
          <ServicesSection services={sheet.services} />
          <CautionsSection cautions={sheet.cautions} />
          <PartySection parties={sheet.parties} />
          <BarSection bar={sheet.bar} />
          <Section title="Note pour le client" meta={sheet.notes.public.edited && <span className="ui-sd-meta">{sheet.notes.public.edited}</span>}>
            <NoteBlock
              note={sheet.notes.public}
              field="public_notes"
              label="Note pour le client"
              placeholder="Ce que le client doit savoir sur son séjour…"
              empty="Aucune note. Cliquer pour en ajouter une."
              look="plain"
              editor={sheet.editor}
            />
            <p className="ui-sd-note-hint">Affichée sur sa page web. Aucun email ne part à l’enregistrement.</p>
          </Section>
          <BillingSection billing={sheet.billing} stayId={sheet.id} editor={sheet.editor} />
          <Reporting reporting={sheet.reporting} />
        </div>
        <div className="ui-sd-bottom">
          <Said message={message} onHide={() => setMessage(null)} />
          <Foot sheet={sheet} editUrl={editUrl} />
        </div>
      </div>
    </GesturesProvider>
  )
}

function withReturn(editUrl: string, id: number) {
  const back = new URL(window.location.href)
  back.searchParams.set('open_stay', String(id))
  return `${editUrl}?return_to=${encodeURIComponent(back.pathname + back.search)}`
}

function Head({ sheet, onClose }: { sheet: Sheet; onClose?: () => void }) {
  return (
    <header className="ui-sd-head">
      <div className="ui-sd-top">
        <p className="ui-over ui-sd-over">{sheet.over}</p>
        <div className="ui-sd-tools">
          <a className="ui-ibtn" href={sheet.actions.duplicateUrl} title="Dupliquer ce séjour (nouvelles dates à choisir)" aria-label="Dupliquer ce séjour">
            <Icon name="copy" size={18} />
          </a>
          {onClose && <IconButton icon="x" label="Fermer" onClick={onClose} />}
        </div>
      </div>
      <h2 className="ui-sd-title">
        {sheet.platform && (
          <span role="img" className={`ui-sd-pf is-${sheet.platform}`} aria-label={PLATFORMS[sheet.platform]} title={`Réservation provenant de ${PLATFORMS[sheet.platform]}`}>
            <PlatformIcon platform={sheet.platform} />
          </span>
        )}
        {sheet.title}
      </h2>
      <p className="ui-sd-when">{sheet.when}</p>
      {/* Annulé sort du chemin : ce n'est plus une étape. */}
      {sheet.canceled ? (
        <p className="ui-sd-steps">
          <Status kind="no" label="Annulé" />
        </p>
      ) : (
        <Steps step={sheet.step} deposit={sheet.deposit} />
      )}
      {sheet.deadline && (
        <p className="ui-sd-steps">
          <Status {...sheet.deadline} />
        </p>
      )}
      {sheet.tags.length > 0 && (
        <div className="ui-sd-badges">
          {sheet.tags.map((tag) => (
            <span key={tag.label} title={tag.title}>
              <Badge tone={tag.tone}>{tag.label}</Badge>
            </span>
          ))}
        </div>
      )}
    </header>
  )
}

// Demande → Pré-confirmé → Confirmé.
function Steps({ step, deposit }: { step: number; deposit: string }) {
  return (
    <ol className="ui-sd-steps" aria-label="Où en est le dossier">
      {['Demande', 'Pré-confirmé', 'Confirmé'].map((label, rank) => {
        const done = rank < step || step === 2
        return (
          <li key={label} className={done ? 'is-done' : rank === step ? 'is-now' : 'is-todo'} aria-current={rank === step ? 'step' : undefined}>
            <i aria-hidden="true">{done && <Icon name="check" size={12} />}</i>
            <span>
              {label}
              {rank === 1 && step === 1 && <small> · {deposit}</small>}
            </span>
          </li>
        )
      })}
    </ol>
  )
}

function Facts({ sheet }: { sheet: Sheet }) {
  const { facts, contact } = sheet
  return (
    <>
      <dl className="ui-sd-facts">
        <div>
          <dt>Arrivée</dt>
          <dd>{facts.arrival ?? '—'}</dd>
        </div>
        <div>
          <dt>Départ</dt>
          <dd>{facts.departure ?? '—'}</dd>
        </div>
        <div>
          <dt>Personnes</dt>
          <dd>{facts.people ?? '—'}</dd>
        </div>
        <div>
          <dt>Client</dt>
          <dd>
            <a className="ui-sd-link" href={facts.customerUrl}>
              {facts.customer}
            </a>
            {facts.visit && <small> · {facts.visit}</small>}
          </dd>
        </div>
      </dl>
      {/* Joindre le client d'un geste : qui prépare un accueil lui répond d'ici. */}
      <div className="ui-sd-contact">
        {contact.phone && (
          <a className="ui-chip" href={`tel:${contact.phone}`}>
            <Icon name="phone" size={16} />
            {contact.phone}
          </a>
        )}
        {contact.email && (
          <a className="ui-chip" href={`mailto:${contact.email}`} title={`Écrire à ${contact.email}`}>
            <Icon name="mail" size={16} />
            <span className="ui-sd-ellipsis">{contact.email}</span>
          </a>
        )}
        {!contact.email && contact.noEmail && <span className="ui-muted">Pas d’adresse email, aucune notification envoyée</span>}
        {contact.pageUrl && (
          <a className="ui-sd-out" href={contact.pageUrl} target="_blank" rel="noopener">
            <Icon name="external" size={16} />
            Page client
          </a>
        )}
      </div>
    </>
  )
}

// Une demande de modification est une décision à prendre, avant l'argent et la composition.
function Change({ change }: { change: PendingChange }) {
  const [reason, setReason] = useState('')
  return (
    <Section title="Demande de modification en attente">
      <dl className="ui-sd-money">
        <div>
          <dt>Total actuel</dt>
          <dd>{change.currentTotal}</dd>
        </div>
        <div>
          <dt>Total proposé</dt>
          <dd>{change.newTotal}</dd>
        </div>
        <div>
          <dt>Différence</dt>
          <dd>{change.delta}</dd>
        </div>
      </dl>
      {change.refund && (
        <Notice tone="todo" title="Remboursement attendu">
          <p>{change.refund.notice}</p>
          {change.refund.iban && (
            <p>
              {change.refund.iban} <CopyButton text={change.refund.iban} label="Copier l’IBAN" />
            </p>
          )}
        </Notice>
      )}
      <div className="ui-sd-compare">
        <Side title="Actuel" lines={change.current} />
        <Side title="Proposé" lines={change.proposed} />
      </div>
      <ActForm
        url={change.refuseUrl}
        data={() => ({ refusal_reason: reason })}
        submit="Refuser"
        extra={
          <Act url={change.approveUrl} method="post" icon="check" confirm={{ title: 'Appliquer cette modification au séjour ?', text: 'Le client est prévenu par email.', confirmLabel: 'Appliquer' }}>
            Approuver
          </Act>
        }
      >
        <div className="ui-pay-wide">
          <TextField label="Motif du refus" hint="Obligatoire pour refuser : le client le reçoit." required value={reason} onChange={(event) => setReason(event.target.value)} />
        </div>
      </ActForm>
    </Section>
  )
}

function Side({ title, lines }: { title: string; lines: PendingChange['current'] }) {
  return (
    <div>
      <h4>{title}</h4>
      <ul>
        {lines.map((line, index) => (
          <li key={index}>
            {line.label}
            {line.amount && <b> {line.amount}</b>}
          </li>
        ))}
      </ul>
    </div>
  )
}

function Composition({ lines, editUrl }: { lines: Sheet['composition']; editUrl: string }) {
  return (
    <Section
      title="Composition"
      meta={
        <a className="ui-card-link" href={editUrl}>
          Modifier
        </a>
      }
    >
      {lines.length > 0 ? (
        <Items>
          {lines.map((line, index) => (
            <Item key={index} icon={line.icon} title={line.title} detail={line.detail} amount={line.amount} statuses={line.status ? [line.status] : []} />
          ))}
        </Items>
      ) : (
        <div className="ui-sd-empty">
          <p>Rien dans ce séjour pour l’instant.</p>
          <Button small href={editUrl}>
            Composer le séjour
          </Button>
        </div>
      )}
    </Section>
  )
}

function Timeline({ steps }: { steps: Sheet['timeline'] }) {
  if (steps.length === 0) return null
  return (
    <Section title="Déroulé">
      <ol className="ui-sd-flow">
        {steps.map((step, index) => (
          <li key={index}>
            <b>{step.title}</b>
            {step.detail && <span>{step.detail}</span>}
            {step.note && <em>{step.note}</em>}
          </li>
        ))}
      </ol>
    </Section>
  )
}

function KitchenSection({ kitchen }: { kitchen: Kitchen }) {
  return (
    <Section
      title="Cuisine"
      meta={
        <a className="ui-card-link" href={kitchen.newUrl}>
          Ajouter une demande
        </a>
      }
    >
      {kitchen.uncovered.length > 0 && (
        <Notice tone="no" title={kitchen.uncovered.length > 1 ? `${kitchen.uncovered.length} services à couvrir` : '1 service à couvrir'}>
          <ul>
            {kitchen.uncovered.map((order) => (
              <li key={order.id}>
                {order.label}
                {order.reason && ` (${order.reason})`}
              </li>
            ))}
          </ul>
        </Notice>
      )}
      {kitchen.orders.length > 0 ? (
        <>
          <Items>
            {kitchen.orders.map((order) => (
              <Item
                key={order.id}
                icon="chef"
                title={order.trio ? `${order.label} (formule trio)` : order.label}
                detail={`${order.date} · ${order.responsible ? `${order.responsible} s’en charge` : 'personne ne s’en charge'}`}
                statuses={order.statuses}
              >
                {order.notes && <span>{order.notes}</span>}
                {order.reason && <span className="ui-error">{order.reason}</span>}
                {order.shoppingUrl && (
                  <a className="ui-card-link" href={order.shoppingUrl} target="_blank" rel="noopener">
                    Liste de courses
                  </a>
                )}
              </Item>
            ))}
          </Items>
          <div className="ui-sd-add">
            <a className="ui-card-link" href={kitchen.url}>
              Suivre dans Cuisine
            </a>
          </div>
        </>
      ) : (
        <p className="ui-empty">Aucun repas, buffet ni apéro sur ce séjour.</p>
      )}
    </Section>
  )
}

// Ce qui ne sert qu'aux statistiques, à part de la facturation.
function Reporting({ reporting }: { reporting: Sheet['reporting'] }) {
  const { act } = useGestures()
  return (
    <Section title="Reporting">
      <SearchableSelect
        label="Type de groupe"
        placeholder="Choisir un type…"
        clearable
        options={reporting.options}
        value={reporting.value}
        onChange={(value) => value !== reporting.value && act(reporting.url, 'patch', { stay: { category: value } })}
      />
    </Section>
  )
}

// Le retour d'un geste, au pied de la fiche : on le voit d'où qu'on ait agi. Une
// réussite s'efface seule ; un refus reste jusqu'à ce qu'on le ferme.
function Said({ message, onHide }: { message: Message | null; onHide: () => void }) {
  useEffect(() => {
    if (message?.tone !== 'ok') return
    const timer = setTimeout(onHide, 6000)
    return () => clearTimeout(timer)
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [message])
  return (
    <div role="status" aria-live="polite">
      {message && (
        <div className={`ui-sd-flash${message.tone === 'no' ? ' is-alert' : ''}`}>
          <p>{message.text}</p>
          <IconButton icon="x" label="Masquer le message" small onClick={onHide} />
        </div>
      )}
    </div>
  )
}

type Question = { data: object; url: string; method: 'post' | 'patch'; ask: Ask }

function Foot({ sheet, editUrl }: { sheet: Sheet; editUrl: string }) {
  const { act, busy } = useGestures()
  const { actions } = sheet
  const [question, setQuestion] = useState<Question | null>(null)
  const [past, setPast] = useState(false)
  const status = (value: string, ask: Ask): Question => ({ url: actions.statusUrl, method: 'patch', data: { status: value }, ask })
  const confirmed = actions.status === 'confirmed'

  const items: MenuItem[] = []
  if (!confirmed) items.push({ label: 'Modifier le séjour', icon: 'pencil', href: editUrl })
  if (actions.preConfirmUrl) items.push({ label: 'Pré-confirmer et demander l’acompte', icon: 'wallet', href: actions.preConfirmUrl })
  if (actions.email) {
    const { url, label } = actions.email
    const ask = { title: 'Envoyer l’email de confirmation au client ?', text: sheet.contact.email, confirmLabel: 'Envoyer l’email' }
    items.push({ label, icon: 'mail', onSelect: () => setQuestion({ url, method: 'post', data: {}, ask }) })
  }
  if (confirmed) {
    const ask = { title: 'Repasser ce séjour en attente ?', confirmLabel: 'Repasser en attente' }
    items.push({ label: 'Repasser en attente', icon: 'undo', onSelect: () => setQuestion(status('pending', ask)) })
  }
  // Refuser ÉCRIT au client (motif obligatoire) ; annuler est silencieux.
  if (actions.refuseUrl) items.push({ label: 'Refuser la demande…', icon: 'x', danger: true, href: actions.refuseUrl })
  if (!sheet.canceled) {
    const ask = { title: 'Annuler ce séjour ?', text: 'Ses dates se libèrent. Aucun email ne part au client.', confirmLabel: 'Annuler le séjour', cancelLabel: 'Garder le séjour', danger: true }
    items.push({ label: 'Annuler le séjour', icon: 'trash', danger: true, onSelect: () => setQuestion(status('canceled', ask)) })
  }

  return (
    <footer className="ui-sd-foot">
      <p className="ui-sd-hint">{actions.hint}</p>
      {items.length > 0 && <Menu label="Autres actions" items={items} />}
      {sheet.canceled ? (
        <Button variant="primary" onClick={() => setQuestion(status('pending', { title: 'Réactiver ce séjour ?', text: 'Il revient en attente.', confirmLabel: 'Réactiver le séjour' }))}>
          Réactiver le séjour
        </Button>
      ) : confirmed ? (
        <Button variant="primary" href={editUrl}>
          Modifier le séjour
        </Button>
      ) : (
        <Button
          variant="primary"
          onClick={() => (actions.past ? setPast(true) : setQuestion(status('confirmed', { title: 'Confirmer ce séjour ?', text: actions.hint, confirmLabel: 'Confirmer le séjour' })))}
        >
          Confirmer le séjour
        </Button>
      )}
      {question && (
        <AskFirst
          ask={question.ask}
          open
          busy={busy === gestureKey(question.url, question.method, question.data)}
          onConfirm={async () => {
            await act(question.url, question.method, question.data)
            setQuestion(null)
          }}
          onCancel={() => setQuestion(null)}
        />
      )}
      {actions.past && <PastConfirm past={actions.past} url={actions.statusUrl} open={past} onClose={() => setPast(false)} />}
    </footer>
  )
}

// Confirmer un séjour déjà passé est une régularisation : faut-il écrire ?
function PastConfirm({ past, url, open, onClose }: { past: NonNullable<Sheet['actions']['past']>; url: string; open: boolean; onClose: () => void }) {
  return (
    <Dialog
      open={open}
      onClose={onClose}
      title="Ce séjour est déjà passé"
      footer={
        <>
          <Act url={url} variant="primary" data={{ status: 'confirmed', notify_customer: '0' }}>
            Confirmer sans email
          </Act>
          <Act url={url} data={{ status: 'confirmed', notify_customer: '1' }}>
            Confirmer et envoyer l’email
          </Act>
          <Button small variant="ghost" onClick={onClose}>
            Retour
          </Button>
        </>
      }
    >
      <p>Il s’est terminé le {past.ended}. Faut-il envoyer au client l’email « Votre séjour est confirmé » ?</p>
      <p className="ui-hint">
        Destinataire : {past.email}.{past.sent && ` Un email de confirmation est déjà parti le ${past.sent}.`}
      </p>
    </Dialog>
  )
}
