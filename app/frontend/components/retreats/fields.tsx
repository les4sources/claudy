import { useState, useRef, type InputHTMLAttributes, type ReactNode } from 'react'
import IntlTelInput from 'intl-tel-input/react'
import { countryTranslations, interfaceTranslations } from 'intl-tel-input/i18n/fr'

import { SearchableSelect } from '../ui/SearchableSelect'
import { checkVat, type VatStatus } from './api'
import { SectionTitle } from './parts'
import type { BillingFields } from './types'

// Les champs que partagent les formulaires des mises au vert (au vouvoiement)
// et des stages (`tu`) : texte, téléphone, facture.
export type Errors = Partial<Record<string, string>>

export const phoneWrong = (tu = false) => `Ce numéro ne semble pas complet. ${tu ? 'Vérifie' : 'Vérifiez'} le pays et les chiffres.`

export function TextField({ id, label, error, children, ...input }: { id: string; label: string; error?: string; children?: ReactNode } & InputHTMLAttributes<HTMLInputElement>) {
  return (
    <div>
      <label className="mav-lab" htmlFor={id}>{label}</label>
      <input id={id} type="text" className="mav-in" aria-invalid={error ? true : undefined} aria-describedby={error || children ? `${id}-msg` : undefined} {...input} />
      {error ? <p id={`${id}-msg`} className="mav-error">{error}</p> : children}
    </div>
  )
}

type PhoneProps = { value: string; onChange: (value: string) => void; onValidity: (valid: boolean | null) => void; error?: string; tu?: boolean }

export function PhoneField({ value, onChange, onValidity, error, tu = false }: PhoneProps) {
  const [state, setState] = useState<'' | 'ok' | 'wrong'>('')
  const known = useRef<boolean | null>(null)
  const problem = error || (state === 'wrong' ? phoneWrong(tu) : '')

  return (
    <div>
      <label className="mav-lab" htmlFor="phone">Téléphone *</label>
      <IntlTelInput
        initialValue={value}
        usePreciseValidation
        // Rappelé à chaque rendu par la bibliothèque : seul un vrai
        // changement compte, sinon la page tourne en boucle.
        onChangeNumber={(number) => {
          if (number === value) return
          onChange(number)
          setState('')
        }}
        onChangeValidity={(valid) => {
          known.current = valid
          onValidity(valid)
        }}
        initOptions={{
          initialCountry: 'be', countryOrder: ['be', 'fr', 'nl', 'lu', 'de'], strictMode: true, formatAsYouType: true,
          i18n: { ...countryTranslations, ...interfaceTranslations }, loadUtils: () => import('intl-tel-input/utils'),
        }}
        inputProps={{
          id: 'phone', className: 'mav-in', autoComplete: 'tel', 'aria-describedby': 'phone-msg', 'aria-invalid': problem ? true : undefined,
          onBlur: () => setState(!value || known.current === null ? '' : known.current ? 'ok' : 'wrong'),
        }}
      />
      <p id="phone-msg" role="status" className={problem ? 'mav-error' : state === 'ok' ? 'mav-ok' : 'mav-hint'}>
        {problem || (state === 'ok' ? '✓ Numéro valide' : `Pour ${tu ? 'te' : 'vous'} joindre facilement avant la confirmation.`)}
      </p>
    </div>
  )
}

type InvoiceProps = {
  contact: BillingFields
  set: (patch: Partial<BillingFields>) => void
  errors: Errors
  countries: { value: string; label: string }[]
  path: string
  // Repris comme raison sociale tant qu'elle est vide.
  defaultName: string
  tu?: boolean
}

export function missingBilling(contact: BillingFields, tu = false): Errors {
  if (!contact.invoiceRequested) return {}
  const say = tu ? 'Indique' : 'Indiquez'
  const errors: Errors = {}
  const need = (field: keyof BillingFields, message: string) => {
    if (!String(contact[field]).trim()) errors[field] = message
  }
  need('billingName', `${say} la raison sociale ou le nom à mettre sur la facture.`)
  if (!contact.billingNoVat) need('billingVat', `${say} le numéro de TVA, ou ${tu ? 'coche' : 'cochez'} « Sans numéro de TVA ».`)
  need('billingAddress', `${say} l'adresse de facturation.`)
  need('billingZip', `${say} le code postal.`)
  need('billingCity', `${say} la localité.`)
  return errors
}

export function Invoice({ contact, set, errors, countries, path, defaultName, tu = false }: InvoiceProps) {
  const field = (name: keyof BillingFields, label: string, props: InputHTMLAttributes<HTMLInputElement> = {}) => (
    <TextField id={name} label={label} error={errors[name]} value={String(contact[name])} onChange={(event) => set({ [name]: event.target.value })} {...props} />
  )

  return (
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
            onChange={() => set({ invoiceRequested: true, billingName: contact.billingName || defaultName })}
          />
          Oui, une facture
        </label>
      </div>
      {contact.invoiceRequested && (
        <>
          <p className="mav-hint">La facture sera émise après {tu ? 'ton stage' : 'votre venue'}.</p>
          {field('billingName', 'Raison sociale *')}
          <VatField contact={contact} set={set} error={errors.billingVat} path={path} tu={tu} />
          {field('billingAddress', 'Adresse *', { placeholder: 'Rue et numéro', autoComplete: 'street-address' })}
          <div className="mav-three">
            {field('billingZip', 'Code postal *', { autoComplete: 'postal-code' })}
            {field('billingCity', 'Localité *', { autoComplete: 'address-level2' })}
            <SearchableSelect label="Pays" options={countries} value={contact.billingCountry} onChange={(billingCountry) => set({ billingCountry })} />
          </div>
        </>
      )}
    </section>
  )
}

const VAT_TEXT: Partial<Record<VatStatus | 'checking', string>> = {
  valid: '✓ Numéro vérifié dans le registre européen',
  not_applicable: 'Ce pays ne figure pas dans le registre européen : nous vérifierons le numéro.',
  unavailable: 'Le registre européen ne répond pas : nous vérifierons le numéro.',
  checking: 'Vérification en cours…',
}
const vatErrors = (tu: boolean): Partial<Record<VatStatus, string>> => ({
  format: `Ce numéro de TVA ne semble pas correct. ${tu ? 'Vérifie' : 'Vérifiez'} les chiffres (ex. : BE0123456749).`,
  invalid: `Ce numéro est inconnu du registre européen. ${tu ? 'Vérifie-le, ou coche' : 'Vérifiez-le, ou cochez'} « Sans numéro de TVA ».`,
})

// Vérifié dès qu'on quitte le champ (Michael, 2026-12-22).
function VatField({ contact, set, error, path, tu = false }: Pick<InvoiceProps, 'contact' | 'set' | 'path' | 'tu'> & { error?: string }) {
  const [status, setStatus] = useState<VatStatus | 'checking' | ''>('')
  const typed = useRef(contact.billingVat)

  const verify = async () => {
    const number = contact.billingVat.trim()
    if (!number || status === 'checking') return
    typed.current = number
    setStatus('checking')
    const result = await checkVat(path, number, contact.billingCountry)
    // Retapé entre-temps : cette réponse ne vaut plus rien.
    if (typed.current !== number) return
    typed.current = result.number
    if (result.number !== number) set({ billingVat: result.number })
    setStatus(result.status)
  }

  const problem = contact.billingNoVat ? '' : error || (status && status !== 'checking' ? vatErrors(tu)[status] : '')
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
