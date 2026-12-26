import { useRef, useState, type InputHTMLAttributes } from 'react'

import { formatCents } from '../../utils/money'
import { Invoice, missingBilling, PhoneField, phoneWrong, TextField, type Errors } from '../retreats/fields'
import { Pill, Questions, SectionTitle } from '../retreats/parts'
import { FORM_PATH } from './api'
import type { Catalog, ContactFields, WorkshopEstimate } from './types'

type Step = 'dates' | 'lieu'
type Props = {
  catalog: Catalog
  contact: ContactFields
  update: (patch: Partial<ContactFields>) => void
  errors: Errors
  estimate: WorkshopEstimate | null
  sending: '' | 'request' | 'quote'
  onSend: (kind: 'request' | 'quote') => void
  onBack: (step?: Step) => void
}

// Les refus qui se règlent à une étape précédente.
const EARLIER: Record<string, Step> = { type: 'dates', dates: 'dates', campers: 'dates', lodgingId: 'lieu', tiny: 'lieu', hall: 'lieu', kitchen: 'lieu' }

export function missingFields(contact: ContactFields): Errors {
  const errors: Errors = {}
  if (!contact.firstName.trim()) errors.firstName = 'Indique ton prénom.'
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(contact.email.trim())) errors.email = 'Indique une adresse e-mail valide.'
  if (!contact.phone.trim()) errors.phone = 'Indique un numéro de téléphone.'
  return { ...errors, ...missingBilling(contact, true) }
}

// Étape 3 : qui organise, le projet, la facture. Puis l'envoi.
export function StepContact({ catalog, contact, update, errors: refused, estimate, sending, onSend, onBack }: Props) {
  const [found, setFound] = useState<Errors>({})
  const phoneValid = useRef<boolean | null>(null)
  const form = useRef<HTMLFormElement>(null)
  const errors: Errors = { ...refused, ...found }

  const set = (patch: Partial<ContactFields>) => {
    update(patch)
    // Un champ qu'on corrige perd son message (vide = plus d'erreur).
    setFound((current) => ({ ...current, ...Object.fromEntries(Object.keys(patch).map((field) => [field, ''])) }))
  }

  const send = (kind: 'request' | 'quote') => {
    const problems = missingFields(contact)
    if (!problems.phone && phoneValid.current === false) problems.phone = phoneWrong(true)
    setFound(problems)
    if (Object.keys(problems).length === 0) return onSend(kind)
    window.setTimeout(() => form.current?.querySelector<HTMLElement>('[aria-invalid="true"]')?.focus(), 0)
  }

  const field = (name: keyof ContactFields, label: string, props: InputHTMLAttributes<HTMLInputElement> = {}) => (
    <TextField id={name} label={label} error={errors[name]} value={String(contact[name])} onChange={(event) => set({ [name]: event.target.value })} {...props} />
  )
  const pills = (name: 'organizerType' | 'recurring', label: string, options: string[]) => (
    <div role="group" aria-label={label}>
      <span className="mav-lab" aria-hidden="true">{label}</span>
      <div className="mav-pills">
        {options.map((option) => (
          <Pill key={option} on={contact[name] === option} onClick={() => set({ [name]: contact[name] === option ? '' : option })}>{option}</Pill>
        ))}
      </div>
    </div>
  )

  const earlier = Object.entries(EARLIER).filter(([key]) => errors[key])

  return (
    <>
      <h1 className="mav-f mav-h1">Tes coordonnées</h1>
      <p className="mav-intro">Pour que nous puissions confirmer ta réservation.</p>
      <form
        ref={form} className="mav-card mav-form" noValidate
        onSubmit={(event) => {
          event.preventDefault()
          if (!sending) send('request')
        }}
      >
        {(errors.base || earlier.length > 0) && (
          <div className="mav-alert" role="alert">
            {errors.base && <p>{errors.base}</p>}
            {earlier.map(([key, step]) => (
              <p key={key}>
                {errors[key]}{' '}
                <button type="button" className="mav-link" onClick={() => onBack(step)}>Modifier</button>
              </p>
            ))}
          </div>
        )}
        <section className="mav-fields">
          <SectionTitle>Qui organise ?</SectionTitle>
          <div className="mav-two">
            {field('firstName', 'Prénom *', { autoComplete: 'given-name' })}
            {field('lastName', 'Nom', { autoComplete: 'family-name' })}
          </div>
          <div className="mav-two">
            {field('email', 'E-mail *', { type: 'email', autoComplete: 'email' })}
            <PhoneField tu value={contact.phone} onChange={(phone) => set({ phone })} onValidity={(valid) => (phoneValid.current = valid)} error={errors.phone} />
          </div>
          {pills('organizerType', 'Tu organises en tant que…', catalog.organizerTypes)}
          {field('organization', 'Nom de ta structure', { autoComplete: 'organization', placeholder: 'Si tu en as une' })}
        </section>

        <section className="mav-fields">
          <SectionTitle>Un mot sur ton stage</SectionTitle>
          <div>
            <label className="mav-lab" htmlFor="project">Ce que nous devons savoir</label>
            <textarea
              id="project" rows={4} maxLength={4000} className="mav-in" value={contact.project} onChange={(event) => set({ project: event.target.value })}
              placeholder="Ex. : le déroulé d'une journée, un ou deux lits de plus en mezzanine, un besoin d'accessibilité, une question…"
            />
          </div>
          {pills('recurring', 'Ton stage revient-il chaque année ?', catalog.recurring)}
          <label className="mav-check">
            <input type="checkbox" checked={contact.shuttle} onChange={(event) => set({ shuttle: event.target.checked })} />
            Une navette depuis la gare d'Yvoir nous aiderait (selon disponibilités)
          </label>
        </section>

        <Invoice
          tu contact={contact} set={set} errors={errors} countries={catalog.countries} path={FORM_PATH}
          defaultName={contact.organization || [contact.firstName, contact.lastName].filter(Boolean).join(' ')}
        />

        <div role="note" className="mav-after">
          <p className="mav-f">Et ensuite ?</p>
          <ol>
            <li>Nous vérifions ta demande et te confirmons ta réservation sous 72h ouvrées.</li>
            <li>Tu verses l'acompte{estimate ? ` de ${formatCents(estimate.depositCents)}` : ''} pour bloquer tes dates : 50 % du total hors activités.</li>
            <li>Nous préparons ton accueil et notons tes activités au calendrier.</li>
          </ol>
          <p className="mav-hint">Rien n'est prélevé aujourd'hui.</p>
        </div>

        <div className="mav-actions">
          <button type="button" className="mav-link" onClick={() => onBack('lieu')}>← Le lieu</button>
          <button type="submit" className="mav-btn" disabled={sending !== ''}>
            {sending === 'request' ? 'Envoi en cours…' : <>Envoyer ma demande de réservation <span aria-hidden="true">→</span></>}
          </button>
        </div>
        <div className="mav-quote">
          <div>
            <p className="mav-f">Besoin d'y réfléchir ?</p>
            <p className="mav-hint">Garde ce prix : un devis en PDF, valable 30 jours, aussi envoyé par e-mail. Il ne bloque pas tes dates.</p>
          </div>
          <button type="button" className="mav-btn is-second" disabled={sending !== ''} onClick={() => send('quote')}>
            {sending === 'quote' ? 'Préparation du devis…' : 'Recevoir un devis PDF'}
          </button>
        </div>
      </form>
      <Questions tu />
    </>
  )
}
