import { useRef, useState, type InputHTMLAttributes } from 'react'

import { formatCents } from '../../utils/money'
import { FORM_PATH } from './api'
import { Invoice, missingBilling, PhoneField, phoneWrong, TextField, type Errors } from './fields'
import { Pill, Questions, SectionTitle } from './parts'
import type { Catalog, ContactFields, Estimate } from './types'

type Props = {
  catalog: Catalog
  contact: ContactFields
  update: (patch: Partial<ContactFields>) => void
  errors: Errors
  estimate: Estimate | null
  overnight: boolean
  sending: '' | 'request' | 'quote'
  onSend: (kind: 'request' | 'quote') => void
  onBack: (step?: 'dates' | 'programme') => void
}

const PHONE_MISSING = 'Indiquez un numéro de téléphone.'
// Les refus qui se règlent à une étape précédente.
const EARLIER = { dates: 'dates', lodgingId: 'programme', tiny: 'programme', hall: 'programme' } as const

export function missingFields(contact: ContactFields): Errors {
  const errors: Errors = {}
  const need = (field: keyof ContactFields, message: string) => {
    if (!String(contact[field]).trim()) errors[field] = message
  }
  need('organization', 'Indiquez le nom de votre organisation.')
  need('firstName', 'Indiquez votre prénom.')
  if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(contact.email.trim())) errors.email = 'Indiquez une adresse e-mail valide.'
  need('phone', PHONE_MISSING)
  return { ...errors, ...missingBilling(contact) }
}

// Étape 3 : qui vous êtes, votre projet, la facture. Puis l'envoi.
export function StepContact({ catalog, contact, update, errors: refused, estimate, overnight, sending, onSend, onBack }: Props) {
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
    if (!problems.phone && phoneValid.current === false) problems.phone = phoneWrong()
    setFound(problems)
    if (Object.keys(problems).length === 0) return onSend(kind)
    // Au premier champ à corriger, une fois les messages affichés.
    window.setTimeout(() => form.current?.querySelector<HTMLElement>('[aria-invalid="true"]')?.focus(), 0)
  }

  const field = (name: keyof ContactFields, label: string, props: InputHTMLAttributes<HTMLInputElement> = {}) => (
    <TextField id={name} label={label} error={errors[name]} value={String(contact[name])} onChange={(event) => set({ [name]: event.target.value })} {...props} />
  )

  const earlier = Object.entries(EARLIER).filter(([key]) => errors[key])

  return (
    <>
      <h1 className="mav-f mav-h1">Vos coordonnées</h1>
      <p className="mav-intro">Pour que nous puissions confirmer votre réservation.</p>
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
          <SectionTitle>Votre organisation</SectionTitle>
          {field('organization', "Nom de l'organisation *", { autoComplete: 'organization' })}
          <div role="group" aria-label="Nous sommes un·e…">
            <span className="mav-lab" aria-hidden="true">Nous sommes un·e…</span>
            <div className="mav-pills">
              {catalog.organizationTypes.map((type) => (
                <Pill key={type} on={contact.organizationType === type} onClick={() => set({ organizationType: contact.organizationType === type ? '' : type })}>{type}</Pill>
              ))}
            </div>
          </div>
        </section>

        <section className="mav-fields">
          <SectionTitle>Personne de contact</SectionTitle>
          <div className="mav-two">
            {field('firstName', 'Prénom *', { autoComplete: 'given-name' })}
            {field('lastName', 'Nom', { autoComplete: 'family-name' })}
          </div>
          <div className="mav-two">
            {field('email', 'E-mail *', { type: 'email', autoComplete: 'email' })}
            <PhoneField value={contact.phone} onChange={(phone) => set({ phone })} onValidity={(valid) => (phoneValid.current = valid)} error={errors.phone} />
          </div>
        </section>

        <section>
          <SectionTitle>Un mot sur votre projet</SectionTitle>
          <label className="mav-lab" htmlFor="project">Votre mise au vert en quelques mots</label>
          <textarea
            id="project" rows={4} maxLength={4000} className="mav-in" value={contact.project} onChange={(event) => set({ project: event.target.value })}
            placeholder="Ex. : préparer notre AG, poser la stratégie entre associés, souder l'équipe après une année chargée…"
          />
          <p className="mav-hint">{catalog.meals.length > 0 ? 'Régimes alimentaires, besoins' : 'Besoins'} d'accessibilité, besoin de navette depuis la gare d'Yvoir : dites-le ici.</p>
        </section>

        <Invoice contact={contact} set={set} errors={errors} countries={catalog.countries} path={FORM_PATH} defaultName={contact.organization} />

        <div role="note" className="mav-after">
          <p className="mav-f">Et ensuite ?</p>
          <ol>
            <li>Nous vérifions votre demande et vous confirmons votre réservation sous 72h ouvrées.</li>
            <li>
              Vous versez l'acompte{estimate ? ` de ${formatCents(estimate.depositCents)}` : ''} pour bloquer vos dates : 50 %{' '}
              {overnight ? 'du logement et de la salle' : 'de la salle'}.
            </li>
            <li>Nous préparons votre accueil et notons vos activités au calendrier.</li>
          </ol>
          <p className="mav-hint">Rien n'est prélevé aujourd'hui.</p>
        </div>

        <div className="mav-actions">
          <button type="button" className="mav-link" onClick={() => onBack('programme')}>← Mon programme</button>
          <button type="submit" className="mav-btn" disabled={sending !== ''}>
            {sending === 'request' ? 'Envoi en cours…' : <>Envoyer ma demande de réservation <span aria-hidden="true">→</span></>}
          </button>
        </div>
        <div className="mav-quote">
          <div>
            <p className="mav-f">Besoin d'y réfléchir ?</p>
            <p className="mav-hint">Gardez ce prix : un devis en PDF, valable 30 jours, aussi envoyé par e-mail. Il ne bloque pas vos dates.</p>
          </div>
          <button type="button" className="mav-btn is-second" disabled={sending !== ''} onClick={() => send('quote')}>
            {sending === 'quote' ? 'Préparation du devis…' : 'Recevoir un devis PDF'}
          </button>
        </div>
      </form>
      <Questions />
    </>
  )
}
