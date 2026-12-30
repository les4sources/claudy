// À qui est ce séjour : un client qu'on retrouve en tapant son nom, ou un
// nouveau. L'email reste facultatif (issue #232) : beaucoup de réservations se
// prennent au téléphone, ce client ne recevra simplement aucun message.
import { useEffect, useRef, useState } from 'react'

import { Button, ChoiceField, Notice, TextField } from '../../ui'
import { fetchJson } from '../sheet'
import { Block } from './Block'
import type { Customer, NewCustomer, Part, StayFormProps } from './types'

const contact = (customer: Customer) => [customer.email, customer.phone].filter(Boolean).join(', ')
const fromName = (name: string): NewCustomer => {
  const [firstName = '', ...rest] = name.trim().split(/\s+/)
  return { firstName, lastName: rest.join(' '), email: '', phone: '', organization: false, organizationName: '' }
}

export function ClientSection({ values, set, errors, url, origin }: Omit<Part, 'options'> & { url: string; origin?: NonNullable<StayFormProps['stay']>['origin'] }) {
  return (
    <Block title="Client">
      <div className="ui-form">
        {values.newCustomer ? (
          <New person={values.newCustomer} error={errors.organizationName} onChange={(newCustomer) => set({ newCustomer })} />
        ) : (
          <Search url={url} customer={values.customer} error={errors.customer} onChange={(customer) => set({ customer })} onNew={(name) => set({ newCustomer: fromName(name) })} />
        )}
        <TextField label="Nom du groupe" placeholder="Facultatif" value={values.groupName} onChange={({ target }) => set({ groupName: target.value })} />
        {origin && (
          <Notice tone="todo" title={origin.catchAll ? 'Ce séjour n’est rattaché à aucun vrai client' : 'La réservation d’origine dit autre chose'}>
            {origin.contacts.map((line) => (
              <p key={line}>{line}</p>
            ))}
          </Notice>
        )}
      </div>
    </Block>
  )
}

function New({ person, error, onChange }: { person: NewCustomer; error?: string; onChange: (person: NewCustomer | null) => void }) {
  const bind = (field: 'firstName' | 'lastName' | 'email' | 'phone' | 'organizationName') => ({
    value: person[field],
    onChange: (event: { target: { value: string } }) => onChange({ ...person, [field]: event.target.value }),
  })
  return (
    <>
      <ChoiceField
        label="Nouveau client"
        options={[
          { value: 'individual', label: 'Particulier' },
          { value: 'organization', label: 'Organisation' },
        ]}
        value={person.organization ? 'organization' : 'individual'}
        onChange={(type) => onChange({ ...person, organization: type === 'organization' })}
      />
      {person.organization && <TextField label="Nom de l’organisation" name="organization_name" error={error} {...bind('organizationName')} />}
      <div className="ui-form-row">
        <TextField label="Prénom" autoComplete="off" autoFocus {...bind('firstName')} />
        <TextField label="Nom" autoComplete="off" {...bind('lastName')} />
      </div>
      <div className="ui-form-row">
        <TextField label="Email (facultatif)" type="email" autoComplete="off" {...bind('email')} />
        <TextField label="Téléphone" type="tel" autoComplete="off" {...bind('phone')} />
      </div>
      <div>
        <Button small variant="ghost" onClick={() => onChange(null)}>
          Choisir un client existant
        </Button>
      </div>
    </>
  )
}

function Search({ url, customer, error, onChange, onNew }: { url: string; customer: Customer | null; error?: string; onChange: (customer: Customer | null) => void; onNew: (name: string) => void }) {
  const [query, setQuery] = useState('')
  const [found, setFound] = useState<Customer[] | null>(null)
  const [broken, setBroken] = useState(false)
  const reopened = useRef(false)

  useEffect(() => {
    const text = query.trim()
    setBroken(false)
    if (text.length < 2) return setFound(null)
    let current = true
    const timer = window.setTimeout(async () => {
      try {
        const { status, body } = await fetchJson<Customer[]>(`${url}?${new URLSearchParams({ q: text })}`)
        if (status !== 200) throw new Error(String(status))
        if (current) setFound(body)
      } catch {
        if (current) {
          setFound(null)
          setBroken(true)
        }
      }
    }, 200)
    return () => {
      current = false
      window.clearTimeout(timer)
    }
  }, [query, url])

  if (customer) {
    return (
      <div className="ui-kt-stay">
        <span>
          <b>{customer.name}</b>
          <small>{contact(customer) || 'Sans email ni téléphone'}</small>
        </span>
        <Button
          small
          onClick={() => {
            reopened.current = true
            onChange(null)
          }}
        >
          Changer de client
        </Button>
      </div>
    )
  }

  const pick = (choice: Customer) => {
    setQuery('')
    onChange(choice)
  }
  return (
    <div>
      <TextField
        label="Chercher un client"
        type="search"
        placeholder="Nom, organisation ou email…"
        autoComplete="off"
        spellCheck={false}
        autoFocus={reopened.current}
        value={query}
        error={error ?? (broken ? 'La recherche n’a pas répondu. Réessaie dans un instant.' : undefined)}
        onChange={(event) => setQuery(event.target.value)}
        // Entrée prend le premier trouvé, sans envoyer le formulaire.
        onKeyDown={(event) => {
          if (event.key !== 'Enter') return
          event.preventDefault()
          if (found?.[0]) pick(found[0])
        }}
      />
      {found && found.length > 0 && (
        <ul className="ui-kt-found" aria-label="Clients trouvés">
          {found.map((choice) => (
            <li key={choice.id}>
              <button type="button" onClick={() => pick(choice)}>
                {choice.name}
                <small>{contact(choice)}</small>
              </button>
            </li>
          ))}
        </ul>
      )}
      <div className="ui-sf-new">
        <span className="ui-hint" role="status">
          {found?.length === 0 && 'Aucun client à ce nom.'}
        </span>
        <Button small variant="ghost" icon="plus" onClick={() => onNew(query)}>
          Nouveau client
        </Button>
      </div>
    </div>
  )
}
