import { useRef, useState, type InputHTMLAttributes, type ReactNode } from 'react'
import IntlTelInput from 'intl-tel-input/react'
import { countryTranslations, interfaceTranslations } from 'intl-tel-input/i18n/fr'

import { formatCents } from '../../utils/money'
import { SearchableSelect } from '../ui/SearchableSelect'
import { checkVat, type VatStatus } from './api'
import { Pill, Questions, SectionTitle } from './parts'
import type { Catalog, ContactFields, Estimate } from './types'

type Errors = Partial<Record<string, string>>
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
const PHONE_WRONG = 'Ce numéro ne semble pas complet. Vérifiez le pays et les chiffres.'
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
  if (contact.invoiceRequested) {
    need('billingName', 'Indiquez la raison sociale ou le nom à mettre sur la facture.')
    if (!contact.billingNoVat) need('billingVat', 'Indiquez le numéro de TVA, ou cochez « Sans numéro de TVA ».')
    need('billingAddress', "Indiquez l'adresse de facturation.")
    need('billingZip', 'Indiquez le code postal.')
    need('billingCity', 'Indiquez la localité.')
  }
  return errors
}

// Étape 3 : qui vous êtes, votre projet, la facture. Puis l'envoi.
export function StepContact({ catalog, contact, update, errors: refused, estimate, overnight, sending, onSend, onBack }: Props) {
  const [found, setFound] = useState<Errors>({})
  const [phoneState, setPhoneState] = useState<'' | 'ok' | 'wrong'>('')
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
    if (!problems.phone && phoneValid.current === false) problems.phone = PHONE_WRONG
    setFound(problems)
    if (Object.keys(problems).length === 0) return onSend(kind)
    // Au premier champ à corriger, une fois les messages affichés.
    window.setTimeout(() => form.current?.querySelector<HTMLElement>('[aria-invalid="true"]')?.focus(), 0)
  }

  const field = (name: keyof ContactFields, label: string, props: InputHTMLAttributes<HTMLInputElement> = {}) => (
    <TextField id={name} label={label} error={errors[name]} value={String(contact[name])} onChange={(event) => set({ [name]: event.target.value })} {...props} />
  )

  const earlier = Object.entries(EARLIER).filter(([key]) => errors[key])
  const phoneError = errors.phone || (phoneState === 'wrong' ? PHONE_WRONG : '')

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
            <div>
              <label className="mav-lab" htmlFor="phone">Téléphone *</label>
              <IntlTelInput
                initialValue={contact.phone}
                usePreciseValidation
                // Rappelé à chaque rendu par la bibliothèque : seul un vrai
                // changement compte, sinon la page tourne en boucle.
                onChangeNumber={(number) => {
                  if (number === contact.phone) return
                  set({ phone: number })
                  setPhoneState('')
                }}
                onChangeValidity={(valid) => {
                  phoneValid.current = valid
                }}
                initOptions={{
                  initialCountry: 'be', countryOrder: ['be', 'fr', 'nl', 'lu', 'de'], strictMode: true, formatAsYouType: true,
                  i18n: { ...countryTranslations, ...interfaceTranslations }, loadUtils: () => import('intl-tel-input/utils'),
                }}
                inputProps={{
                  id: 'phone', className: 'mav-in', autoComplete: 'tel', 'aria-describedby': 'phone-msg', 'aria-invalid': phoneError ? true : undefined,
                  onBlur: () => setPhoneState(!contact.phone || phoneValid.current === null ? '' : phoneValid.current ? 'ok' : 'wrong'),
                }}
              />
              <p id="phone-msg" role="status" className={phoneError ? 'mav-error' : phoneState === 'ok' ? 'mav-ok' : 'mav-hint'}>
                {phoneError || (phoneState === 'ok' ? '✓ Numéro valide' : 'Pour vous joindre facilement avant la confirmation.')}
              </p>
            </div>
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

        <section className="mav-fields">
          <SectionTitle>Facture</SectionTitle>
          <div className="mav-two">
            <label className="mav-opt">
              <input type="radio" name="invoice" checked={!contact.invoiceRequested} onChange={() => set({ invoiceRequested: false })} />
              Pas besoin de facture
            </label>
            <label className="mav-opt">
              <input
                type="radio" name="invoice" checked={contact.invoiceRequested}
                onChange={() => set({ invoiceRequested: true, billingName: contact.billingName || contact.organization })}
              />
              Oui, une facture
            </label>
          </div>
          {contact.invoiceRequested && (
            <>
              <p className="mav-hint">La facture sera émise après votre venue.</p>
              {field('billingName', 'Raison sociale *')}
              <VatField contact={contact} set={set} error={errors.billingVat} />
              {field('billingAddress', 'Adresse *', { placeholder: 'Rue et numéro', autoComplete: 'street-address' })}
              <div className="mav-three">
                {field('billingZip', 'Code postal *', { autoComplete: 'postal-code' })}
                {field('billingCity', 'Localité *', { autoComplete: 'address-level2' })}
                <SearchableSelect label="Pays" options={catalog.countries} value={contact.billingCountry} onChange={(billingCountry) => set({ billingCountry })} />
              </div>
            </>
          )}
        </section>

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

function TextField({ id, label, error, children, ...input }: { id: string; label: string; error?: string; children?: ReactNode } & InputHTMLAttributes<HTMLInputElement>) {
  return (
    <div>
      <label className="mav-lab" htmlFor={id}>{label}</label>
      <input id={id} type="text" className="mav-in" aria-invalid={error ? true : undefined} aria-describedby={error || children ? `${id}-msg` : undefined} {...input} />
      {error ? <p id={`${id}-msg`} className="mav-error">{error}</p> : children}
    </div>
  )
}

const VAT_TEXT: Partial<Record<VatStatus | 'checking', string>> = {
  valid: '✓ Numéro vérifié dans le registre européen',
  not_applicable: 'Ce pays ne figure pas dans le registre européen : nous vérifierons le numéro.',
  unavailable: 'Le registre européen ne répond pas : nous vérifierons le numéro.',
  checking: 'Vérification en cours…',
}
const VAT_ERRORS: Partial<Record<VatStatus, string>> = {
  format: 'Ce numéro de TVA ne semble pas correct. Vérifiez les chiffres (ex. : BE0123456749).',
  invalid: 'Ce numéro est inconnu du registre européen. Vérifiez-le, ou cochez « Sans numéro de TVA ».',
}

// Vérifié dès qu'on quitte le champ (Michael, 2026-12-22).
function VatField({ contact, set, error }: { contact: ContactFields; set: (patch: Partial<ContactFields>) => void; error?: string }) {
  const [status, setStatus] = useState<VatStatus | 'checking' | ''>('')
  const typed = useRef(contact.billingVat)

  const verify = async () => {
    const number = contact.billingVat.trim()
    if (!number || status === 'checking') return
    typed.current = number
    setStatus('checking')
    const result = await checkVat(number, contact.billingCountry)
    // Retapé entre-temps : cette réponse ne vaut plus rien.
    if (typed.current !== number) return
    typed.current = result.number
    if (result.number !== number) set({ billingVat: result.number })
    setStatus(result.status)
  }

  const problem = contact.billingNoVat ? '' : error || (status && status !== 'checking' ? VAT_ERRORS[status] : '')
  const text = contact.billingNoVat ? 'Pas de numéro à vérifier.' : (status && VAT_TEXT[status]) || 'Vérifié en ligne dans le registre européen.'

  return (
    <div>
      <label className="mav-lab" htmlFor="billingVat">Numéro de TVA *</label>
      <input
        id="billingVat" type="text" className="mav-in" autoCapitalize="characters" spellCheck={false} placeholder="BE0123456749"
        value={contact.billingNoVat ? '' : contact.billingVat} disabled={contact.billingNoVat}
        aria-invalid={problem ? true : undefined} aria-describedby="billingVat-msg"
        onChange={(event) => {
          typed.current = event.target.value
          setStatus('')
          set({ billingVat: event.target.value })
        }}
        onBlur={verify}
      />
      <p id="billingVat-msg" role="status" className={problem ? 'mav-error' : status === 'valid' && !contact.billingNoVat ? 'mav-ok' : 'mav-hint'}>
        {problem || text}
      </p>
      <label className="mav-check">
        <input type="checkbox" checked={contact.billingNoVat} onChange={(event) => set({ billingNoVat: event.target.checked, billingVat: contact.billingVat })} />
        Sans numéro de TVA (école, ASBL non assujettie)
      </label>
    </div>
  )
}
